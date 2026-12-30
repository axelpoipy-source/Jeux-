extends Control
## Cinématique d'ouverture (demande d'Axel, 22/12), jouée pendant que le monde se construit : un
## conteur raconte l'humain qui sort de sa grotte, ses visions du passé, du présent et du futur, puis
## la tribu à fonder. Texte, scènes et sons sont dans data/cinematique.json ; la voix, dans
## assets/audio/voix/ (outils/voix_cinematique.py). Toute l'image se déduit de temps, sans état caché.

const HAUTEUR := 228.0          # le tableau, entre les deux bandes noires
const LARGEUR_MAX := 600.0      # au-delà (écrans très larges), noir sur les côtés
const BANDE_HAUT := 14.0
const BANDE_BAS := 28.0
const FONDU := 0.9              # secondes, d'une scène à l'autre
const ECLAIR := 0.45
const BOUFFEES := "cinematique/bouffees.png"
const DESSINEES := ["lueur", "fumee", "grains", "herbes", "rayons", "eclats", "drapeau", "foule", "boulets"]
const LUMIERE := 1 << 8         # calque de lumière réservé à la cinématique

const INCRUSTE := preload("res://assets/shaders/incruste.gdshader")
const INCRUSTE_LISSE := preload("res://assets/shaders/incruste_lisse.gdshader")
const OMBRE_PORTEE := preload("res://assets/shaders/ombre_portee.gdshader")
const PROFONDEUR := 4.5         # une unité vers le fond de l'image vaut autant de sol que 4,5 en travers
const FOULEE := 24.0            # sol parcouru en un cycle de marche (deux pas) par un adulte à l'échelle 1
const PLAN := preload("res://scripts/plan_cinematique.gdshader")

signal fini                     # le joueur a touché « Démarrer »

var hud: CanvasLayer            # pour son thème
var personne: Dictionary = {}
var voulu := 0.0                # part du monde construite (1 : prêt)
var part := 0.0                 # part racontée (1 : la partie peut commencer)
var temps := 0.0
var duree := 1.0
var lignes: Array = []          # {"id", "texte", "son", "debut", "fin"}
var scenes: Array = []          # {"decl", "debut", "fin", "noeud", "couches"}

static var _halo: Texture2D     # la tache des lumières, faite une fois
static var _vignette: Texture2D # les bords assombris, faits une fois

var musiques: Array = []        # {"fichier", "debut", "fin", "monte", "descend", "db"}

var _reg: Dictionary
var _genre := "homme"
var _tableau: Control
var _plans: Array = []          # deux ateliers où se peignent les scènes, une paire et une impaire : {"atelier", "vue"}
var _finesse := 2               # pixels d'atelier par pixel d'art : 2 sur un grand écran, 1 sur un petit
var _chauffe := 0               # scènes déjà peintes une fois sous le noir du début
var _entendu := -1              # dernière scène dont les sons sont prêts
var _voile: ColorRect           # noir ou éclair, entre deux scènes
var _sous_titre: Label
var choix_langue := false      # une première partie : rien à garder, la langue se change d'ici
var _langues: Button
var _choix_langue: VBoxContainer
var _titre: TextureRect         # le logo, au pixel fin
var _decoupes: Dictionary = {}  # phrase -> ses morceaux d'une ligne
var _credit: Label
var _passer: Button
var _demarrer: Button           # à la dernière scène, quand le monde est prêt : lance la partie
var _saut := 0.0                # noir qui se lève après « Passer »
var _voix: AudioStreamPlayer
var _ligne := -1                # la phrase en cours
var _flux: Dictionary = {}      # voix et musiques gardées prêtes
var _boucles: Dictionary = {}   # ambiance -> lecteur
var _sons: Array = []           # {"a", "son", "db"} dans l'ordre
var _prochain_son := 0
var _musique: AudioStreamPlayer
var _retrait := 0.0                # dB retirés à la musique pendant la voix
var _cadre: TextureRect         # les bords assombris, comme au cinéma


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reg = Donnees.cinematique
	_genre = str(Apparence.silhouette(str(personne.get("silhouette", ""))).get("genre", "homme"))
	_ecrire_deroule()
	var noir := ColorRect.new()
	noir.color = Donnees.couleur("nuit_1").darkened(0.7)
	noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	noir.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(noir)
	_tableau = Control.new()
	_tableau.clip_contents = true
	_tableau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tableau)
	_creer_plans()
	for k in scenes.size():
		_creer_scene(scenes[k], _plans[k % 2]["atelier"])
	_cadre = TextureRect.new()
	_cadre.texture = _bords()
	_cadre.stretch_mode = TextureRect.STRETCH_SCALE
	_cadre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tableau.add_child(_cadre)
	_voile = ColorRect.new()
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tableau.add_child(_voile)
	_titre = TextureRect.new()
	_titre.texture = Donnees.texture(_logo())
	_titre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_titre.stretch_mode = TextureRect.STRETCH_SCALE
	_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titre.size = _titre.texture.get_size()
	_titre.tooltip_text = str(_reg["titre"])
	add_child(_titre)
	_credit = _texte(12, "blanc_chaud")
	_credit.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_credit.add_theme_constant_override("outline_size", 4)
	_credit.text = str(_reg["credit"][_genre])
	_sous_titre = _texte(15, "ciel_4")       # lisible sur un téléphone ; toujours sur une ligne, sous l'image (_pages)
	_sous_titre.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_sous_titre.add_theme_constant_override("outline_size", 5)
	_passer = Button.new()
	_passer.name = "Passer"
	_passer.icon = Donnees.texture("ui/icone_vitesse.png")
	_passer.text = str(_reg["passer"])
	_passer.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_passer.add_theme_font_size_override("font_size", 10)
	_passer.focus_mode = Control.FOCUS_NONE
	_passer.custom_minimum_size = Vector2(36, 24)
	_passer.pressed.connect(passer)
	add_child(_passer)
	_passer.reset_size()
	_demarrer = Button.new()
	_demarrer.name = "Demarrer"
	_demarrer.text = str(_reg["demarrer"])
	_demarrer.icon = Donnees.texture("ui/icone_confirmer.png")
	_demarrer.add_theme_font_size_override("font_size", 13)
	_demarrer.focus_mode = Control.FOCUS_NONE
	_demarrer.custom_minimum_size = Vector2(96, 26)
	_demarrer.visible = false
	_demarrer.pressed.connect(demarrer)
	add_child(_demarrer)
	_demarrer.reset_size()
	_poser_langues()
	_voix = AudioStreamPlayer.new()
	_voix.bus = "Voix"
	_voix.volume_db = float(_reg["volume_db"])
	add_child(_voix)
	_musique = AudioStreamPlayer.new()
	_musique.bus = "Musique"
	add_child(_musique)


func _exit_tree() -> void:
	Donnees.oublier_textures("cinematique/")


func _texte(taille: int, teinte: String) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Donnees.couleur(teinte))
	add_child(l)
	return l


## Le logo dans la langue du joueur (outils/assets_cinematique.py).
func _logo() -> String:
	var chemin := str(_reg["logo"])
	var ici := chemin.replace(".png", "_%s.png" % Langue.code)
	return ici if ResourceLoader.exists("res://assets/" + ici) else chemin


# ------------------------------------------------------------------ déroulé
## Les instants de chaque phrase, scène et son, déduits des durées de la voix.
func _ecrire_deroule() -> void:
	var prises: Dictionary = Donnees.cinematique_voix["langues"]      # la même voix, dans chaque langue
	var ailleurs := Langue.code if prises.has(Langue.code) and _genre == "homme" else ""
	var durees: Dictionary = prises[ailleurs] if ailleurs != "" else Donnees.cinematique_voix["durees"]
	var t := float(_reg["attente"])
	var debuts := {}
	var fins := {}
	for l in _reg["lignes"]:
		var accorde: bool = l["texte"] is Dictionary
		var son: String = l["id"] + "_" + _genre       # une phrase commune peut avoir sa prise à part
		if not durees.has(son):
			son = l["id"]
		var d := float(durees[son])
		if ailleurs != "":
			son = ailleurs + "/" + son
		debuts[l["id"]] = t
		fins[l["id"]] = t + d
		lignes.append({"id": l["id"], "texte": l["texte"][_genre] if accorde else l["texte"], "son": son, "debut": t, "fin": t + d})
		t += d + float(l["silence"])
	duree = t + float(_reg["fin"])
	for s in _reg["scenes"]:
		var debut := 0.0 if scenes.is_empty() else float(debuts[s["ligne"]]) + float(s.get("decalage", 0.0))
		if s.has("apres"):       # compté depuis la fin de la phrase, quelle que soit la voix
			debut = float(fins[s["ligne"]]) + float(s["apres"])
		if not scenes.is_empty():
			scenes[-1]["fin"] = debut
		scenes.append({"decl": s, "debut": debut, "fin": duree, "couches": []})
		for b in s.get("sons", []):
			for k in int(b.get("fois", 1)):
				_sons.append({"a": debut + float(b["a"]) + k * float(b.get("tous_les", 0.0)), "son": b["son"], "db": float(b.get("db", 0.0))})
	for m in _reg.get("musiques", []):
		var debut := _debut_scene(m["scene"]) + float(m.get("decalage", 0.0))
		musiques.append({"fichier": m["fichier"], "debut": debut, "fin": _fin_scene(m["jusqua"]) + float(m.get("reste", 0.0)),
			"monte": float(m["monte"]), "descend": float(m["descend"]), "db": float(m["db"]), "depuis": float(m.get("depuis", 0.0)),
			"sous_voix": float(m.get("sous_voix", 8.0))})
	_sons.sort_custom(func(a, b): return a["a"] < b["a"])


func _debut_scene(id: String) -> float:
	for s in scenes:
		if s["decl"]["id"] == id:
			return s["debut"]
	return 0.0


func _fin_scene(id: String) -> float:
	for s in scenes:
		if s["decl"]["id"] == id:
			return s["fin"]
	return duree


## La scène se peint immobile, au pixel près, dans un atelier à part ; la caméra ne déplace que l'image finie, sans
## jamais arrondir (plan_cinematique.gdshader). Ainsi tout avance d'un bloc, comme dans une vidéo.
func _creer_plans() -> void:
	_finesse = 2 if get_window().size.x > 1300 else 1
	for k in 2:
		var a := SubViewport.new()
		a.size = Vector2i(int(_reg["largeur_decor"]), int(HAUTEUR)) * 2 * _finesse
		a.disable_3d = true
		a.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if Donnees.lisse else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		a.snap_2d_transforms_to_pixel = not Donnees.lisse
		a.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(a)
		var v := TextureRect.new()
		v.texture = a.get_texture()
		v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v.stretch_mode = TextureRect.STRETCH_SCALE
		v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.visible = false
		var m := ShaderMaterial.new()
		m.shader = PLAN
		m.set_shader_parameter("decor", Vector2(float(_reg["largeur_decor"]), HAUTEUR))
		v.material = m
		_tableau.add_child(v)
		_plans.append({"atelier": a, "vue": v})


func _creer_scene(s: Dictionary, atelier: SubViewport) -> void:
	var n := Node2D.new()
	n.visible = false
	n.scale = Vector2.ONE * 2.0 * _finesse
	n.position = Vector2(atelier.size.x / 2.0, 0)
	atelier.add_child(n)
	s["noeud"] = n
	for c in s["decl"]["couches"]:
		c["_debut"] = s["debut"]
		var couche := {"decl": c}
		var gens: Dictionary = s["decl"].get("gens", {})
		if _vivant(c):
			_tracer_marche(couche, s["fin"] - s["debut"])
			if gens.has("sol") and not couche["pas"].is_empty():
				var traces := Node2D.new()
				traces.draw.connect(_dessiner_pas.bind(traces, couche, gens))
				traces.light_mask = LUMIERE
				n.add_child(traces)
				couche["traces"] = traces
		couche["noeud"] = _creer_couche(n, c)
		if _vivant(c) and not gens.is_empty():
			_incruster(couche, gens)
		s["couches"].append(couche)


func _creer_couche(parent: Node2D, c: Dictionary) -> Node2D:
	var n: Node2D
	if c.has("repete"):
		n = Node2D.new()
		n.draw.connect(_dessiner_suite.bind(n, c["repete"]))
	elif c.has("image"):
		var sp := Sprite2D.new()
		sp.texture = Donnees.texture(c["image"])
		sp.centered = false
		var t := sp.texture.get_size()
		sp.offset = Vector2(-t.x / 2, -t.y if c.get("au_pied", false) else 0.0)
		n = sp
	elif c.has("decoupe"):
		n = _creer_decoupe(c)
	elif c.has("drapeau"):
		n = Node2D.new()
		n.draw.connect(_dessiner_drapeau.bind(n, c["drapeau"]))
	elif c.has("foule"):
		n = Node2D.new()
		n.draw.connect(_dessiner_foule.bind(n, c))
	elif c.has("boulets"):
		n = Node2D.new()
		n.draw.connect(_dessiner_boulets.bind(n, c))
	elif c.has("humain"):
		n = _creer_humain(c)
	elif c.has("bete"):
		n = _figurant(c)
		if n == null:
			n = FabriqueSprites.creer(Donnees.objets[c["bete"]]["sprite"])
		n.play(c.get("anim", "marche"))
	elif c.has("flammes"):
		var f: Dictionary = Donnees.flammes["types"][c["flammes"]]
		n = FabriqueSprites.creer({"feuille": f["feuille"], "cadre": f["cadre"],
			"animations": {"feu": {"ligne": 0, "frames": f["frames"], "fps": f["fps"]}}})
	elif c.has("anime"):
		n = _figurant(c)
		if n == null:
			n = FabriqueSprites.creer(c["anime"])
		if c.has("anim"):
			n.play(c["anim"])
	elif c.has("lueur"):
		n = Node2D.new()
		n.draw.connect(_dessiner_lueur.bind(n, c))
	elif c.has("lumiere"):
		n = _creer_lumiere(c)
	elif c.has("grains"):
		n = Node2D.new()
		n.draw.connect(_dessiner_grains.bind(n, c["grains"]))
	elif c.has("herbes"):
		n = Node2D.new()
		n.draw.connect(_dessiner_herbes.bind(n, c["herbes"]))
	elif c.has("rayons"):
		n = Node2D.new()
		n.draw.connect(_dessiner_rayons.bind(n, c["rayons"]))
	elif c.has("eclats"):
		n = Node2D.new()
		n.draw.connect(_dessiner_eclats.bind(n, c))
	else:
		n = Node2D.new()
		n.draw.connect(_dessiner_fumee.bind(n, c))
	if c.get("retourne", false) and "flip_h" in n:
		n.flip_h = true
	if n is AnimatedSprite2D and c.has("decale"):      # tous ne marchent pas du même pied
		n.set_frame_and_progress(int(c["decale"]) % n.sprite_frames.get_frame_count(n.animation), 0.0)
	if c.has("ombre_vers"):
		_projeter(n, c["ombre_vers"])
	parent.add_child(n)
	if not c.has("une_fois"):       # un éclair porte déjà sa lumière
		_eclairable(n)
	return n


func _creer_humain(c: Dictionary) -> AnimatedSprite2D:
	var sp: AnimatedSprite2D = _figurant(c)
	if sp != null:
		pass
	elif c["humain"] is String and c["humain"] == "heros":
		sp = Apparence.sprite(personne)
	elif c["humain"] is String:
		sp = FabriqueSprites.creer(Donnees.population["variante_enfant"]["tenues"][""])
	else:
		sp = FabriqueSprites.creer(Donnees.population["variantes"][int(c["humain"])]["tenues"][""])
		sp.material = Apparence.materiau(int(c["humain"]), c.get("traits", {}))
	if c.get("ombre", true):
		var ombre := Node2D.new()
		ombre.show_behind_parent = true
		ombre.draw.connect(func():
			var teinte := Donnees.couleur("nuit_1")
			teinte.a = 0.4
			ombre.draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.28))
			ombre.draw_circle(Vector2.ZERO, 10.0, teinte))
		sp.add_child(ombre)
	return sp


## Une personne ou une bête, à fondre dans le décor et dont les pas suivent le chemin.
static func _vivant(c: Dictionary) -> bool:
	return c.has("humain") or c.has("bete") or c.get("vivant", false)


## Le chemin d'un marcheur, au sol : « trajet » [instant, x, y, taille, sol parcouru, marche ou non] et « pas », l'endroit
## et l'instant où chaque pied se pose. L'image de marche se déduit du sol parcouru : le pied posé ne glisse jamais.
func _tracer_marche(couche: Dictionary, longueur: float) -> void:
	var c: Dictionary = couche["decl"]
	var trajet: Array = []
	if c.has("etapes"):
		for e in c["etapes"]:
			trajet.append([float(e[0]), float(e[1]), float(e[2]), float(e[4]) if e.size() > 4 else 1.0, 0.0, _marche(str(e[3]))])
	elif c.has("vers"):
		var t0 := float(c.get("de", 0.0))
		var t1 := float(c.get("a", longueur + FONDU))
		var e = c.get("echelle", 1.0)
		trajet.append([t0, float(c["x"]), float(c["y"]), float(e[0]) if e is Array else float(e), 0.0, true])
		trajet.append([t1, float(c["vers"][0]), float(c["vers"][1]), float(e[1]) if e is Array else float(e), 0.0, false])
	for k in range(1, trajet.size()):
		trajet[k][4] = trajet[k - 1][4] + sol_parcouru(trajet[k - 1], trajet[k])
	var pas: Array = []
	var demi := _foulee(c) / 2.0
	for k in range(1, trajet.size()):
		var a: Array = trajet[k - 1]
		var b: Array = trajet[k]
		if not a[5] or b[4] - a[4] < 0.01:
			continue
		var n := ceili(a[4] / demi)
		while n * demi < b[4]:
			var f: float = (n * demi - a[4]) / (b[4] - a[4])
			pas.append([lerpf(a[0], b[0], f), lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f), n % 2])
			n += 1
	couche["trajet"] = trajet
	couche["pas"] = pas


## Qui est ce figurant : son nom dans data/vue3d_figurants.json, où outils/lisse/figurants.gd range chacun d'eux.
static func cle_figurant(c: Dictionary) -> String:
	if c.has("bete"):
		return str(c["bete"])
	if c.has("anime"):                 # un habitant d'une autre époque : la même personne, de profil, de face ou de dos
		return str(c["anime"]["feuille"]).get_file().get_basename().trim_suffix(vue_figurant(c))
	if c["humain"] is String:
		return c["humain"]
	var t: Dictionary = c.get("traits", {})
	return "_".join(["gens%d" % int(c["humain"]), t.get("peau", "halee"), t.get("cheveux", "brun"), t.get("vetement", "cuir")])


## « _face », « _dos » ou rien : le côté d'où l'on voit quelqu'un qui a une feuille par côté.
static func vue_figurant(c: Dictionary) -> String:
	var f: String = c["anime"]["feuille"].get_file().get_basename() if c.has("anime") else ""
	return "_face" if f.ends_with("_face") else ("_dos" if f.ends_with("_dos") else "")


## La version 3D montre des gens et des bêtes filmés en 3D ; null à plat, ou si celui-là n'a pas été filmé.
static func _figurant(c: Dictionary) -> AnimatedSprite2D:
	var d: Dictionary = Donnees.figurants.get(cle_figurant(c), {}) if Donnees.lisse else {}
	if d.is_empty():
		return null
	var cote := vue_figurant(c)
	if cote != "":
		d = d.duplicate()
		var a := {}
		for nom: String in d["animations"]:
			if nom.ends_with(cote):
				a[nom.trim_suffix(cote)] = d["animations"][nom]
		d["animations"] = a
	var sp := FabriqueSprites.creer(d)
	sp.set_meta("fin", float(d["fin"]))
	return sp


## Le sol que couvre un tour de ses pas (deux pas), en unités à l'échelle 1.
static func _foulee(c: Dictionary) -> float:
	if Donnees.lisse and (c.has("humain") or c.has("bete") or c.has("anime")):
		var d: Dictionary = Donnees.figurants.get(cle_figurant(c), {})
		if d.has("foulee"):
			return float(d["foulee"])
	return float(c.get("foulee", FOULEE))


static func _marche(anim: String) -> bool:
	return anim.begins_with("marche") or anim.begins_with("course")


## Le sol entre deux points d'un trajet, en unités d'un marcheur à l'échelle 1 (la taille dit la distance à l'œil).
static func sol_parcouru(a: Array, b: Array) -> float:
	return Vector2(b[1] - a[1], (b[2] - a[2]) * PROFONDEUR).length() / ((a[3] + b[3]) / 2.0)


## Sol parcouru à l'instant t de la scène.
static func _sol_a(trajet: Array, t: float) -> float:
	var k := 0
	while k + 1 < trajet.size() and t >= trajet[k + 1][0]:
		k += 1
	if k + 1 >= trajet.size():
		return trajet[k][4]
	return lerpf(trajet[k][4], trajet[k + 1][4], clampf((t - trajet[k][0]) / (trajet[k + 1][0] - trajet[k][0]), 0.0, 1.0))


## La matière d'un personnage pris dans un décor peint ; sert aussi à l'écran « Qui es-tu ? » (creation_personnage.gd).
static func fondre(n: AnimatedSprite2D, gens: Dictionary, grain: float) -> void:
	var ancien := n.material as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = INCRUSTE_LISSE if n.has_meta("fin") else INCRUSTE
	if n.has_meta("fin"):
		m.set_shader_parameter("fin", n.get_meta("fin"))
	if ancien != null:
		for cle in ["de", "vers", "nombre"]:
			m.set_shader_parameter(cle, ancien.get_shader_parameter(cle))
	for cle in ["clair", "sombre", "contour", "brume"]:
		if gens.has(cle):
			m.set_shader_parameter(cle, Color(str(gens[cle])))
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("pieds", float(gens.get("pieds", 0.0)))
	m.set_shader_parameter("sens", -1.0 if n.flip_h else 1.0)
	n.material = m


## Fond un personnage dans sa scène (« gens » : lumière, ombre, contour, brume, sol ; voir data/cinematique.json).
func _incruster(couche: Dictionary, gens: Dictionary) -> void:
	var c: Dictionary = couche["decl"]
	var n: AnimatedSprite2D = couche["noeud"]
	fondre(n, gens, float(_finesse))
	couche["gens"] = gens
	if n.has_node("Projetee"):
		var o := ShaderMaterial.new()
		o.shader = OMBRE_PORTEE
		o.set_shader_parameter("teinte", Color(str(gens.get("ombre", "000000"))))
		o.set_shader_parameter("doux", 0.3 if n.has_meta("fin") else 0.0)
		o.set_shader_parameter("force", float(gens.get("force_ombre", 0.55)))
		n.get_node("Projetee").material = o
		n.get_node("Projetee").modulate = Color.WHITE
	var contact := Node2D.new()      # la tache sombre sous les pieds
	contact.show_behind_parent = true
	contact.light_mask = LUMIERE
	var large := float(c.get("contact", 7.0))
	contact.draw.connect(func():
		for k in 2:
			contact.draw_set_transform(Vector2(0, -0.5), 0.0, Vector2(1.0, 0.26))
			contact.draw_circle(Vector2.ZERO, large * (1.0 - 0.35 * k), Color(Color(str(gens.get("ombre", "000000"))), 0.32)))
	n.add_child(contact)


## La lumière tourne autour de celui qui marche ; elle faiblit loin du feu (« portee »), la brume le gagne au loin.
func _eclairer(couche: Dictionary) -> void:
	var n: Node2D = couche["noeud"]
	if n.position.distance_squared_to(couche.get("eclaire", Vector2.INF)) < 9.0:       # quelques pas plus loin, pas à chaque image
		return
	couche["eclaire"] = n.position
	var g: Dictionary = couche["gens"]
	var m := n.material as ShaderMaterial
	var d := Vector2(float(g["source"][0]), float(g["source"][1])) - (n.position - Vector2(0, 14.0 * n.scale.y))
	m.set_shader_parameter("source", d.normalized() if d.length() > 0.1 else Vector2.UP)
	if g.has("portee"):
		if n.has_node("Projetee"):      # l'ombre fuit le feu et tourne avec celui qui marche
			var fuite := n.position - Vector2(float(g["source"][0]), float(g["source"][1]) + 6.0)
			var loin := maxf(fuite.length(), 1.0)
			var long := clampf(loin / 45.0, 0.7, 1.5)
			var o: Node2D = n.get_node("Projetee")
			o.transform = Transform2D(Vector2(1, 0), Vector2(-fuite.x / loin * long, -fuite.y / loin * long * 0.6), Vector2(0, -1))
		m.set_shader_parameter("face", clampf((float(g["source"][1]) + 6.0 - n.position.y) / 14.0, -1.0, 1.0))
		m.set_shader_parameter("force", clampf(1.25 - d.length() / float(g["portee"]), 0.15, 1.0))
	m.set_shader_parameter("voile", clampf((1.0 - n.scale.y) * float(g.get("voile", 0.0)) + float(g.get("voile_partout", 0.0)), 0.0, 0.8))


## Sous un marcheur : l'empreinte de chacun de ses pas, et la poussière (ou la neige) que son pied soulève.
func _dessiner_pas(n: Node2D, couche: Dictionary, gens: Dictionary) -> void:
	var t: float = temps - float(couche["decl"]["_debut"])
	var voile: float = couche["noeud"].modulate.a
	var trace := Color(str(gens.get("trace", gens["sol"])))
	var sol := Color(str(gens["sol"]))
	var poids := float(couche["decl"].get("contact", 7.0)) / 7.0
	if voile <= 0.0:
		return
	for p in couche["pas"]:
		var age: float = t - p[0]
		if age < 0.0:
			break
		var k: float = p[3] * poids
		if age < 6.0:
			trace.a = 0.4 * voile * minf(1.0, (6.0 - age) / 3.0)
			n.draw_rect(Rect2((Vector2(p[1] - 1.2 * k, p[2] - 1.0 + p[4] * 1.2 * k) * 2.0).round() / 2.0, Vector2(maxf(1.0, 2.4 * k), maxf(0.5, 0.8 * k))), trace)
		if age < 0.7:
			var f := age / 0.7
			sol.a = float(gens.get("poussiere", 0.5)) * voile * (1.0 - f)
			var tirage := hash(int(p[1] * 10.0))
			for q in 2:
				var ou := Vector2(p[1] + (q * 2 - 1) * (1.5 + 3.0 * f) * k, p[2] - (0.8 + 2.6 * f * (0.6 + 0.4 * ((tirage + q) % 3))) * k)
				var taille := clampi(roundi((1.4 + 2.2 * f) * k) - 1, 0, 17)
				n.draw_texture_rect_region(Donnees.texture(BOUFFEES), Rect2((ou * 2.0).round() / 2.0 - Vector2(21, 21), Vector2(42, 42)), Rect2(taille * 42, ((tirage + q) % 4) * 42, 42, 42), sol)


## Un morceau du décor lui-même (« points » en pixels de l'image), reposé à sa place : il peut bouger (recul, balance)
## tout en gardant la lumière, l'ombre et le grain de la peinture.
func _creer_decoupe(c: Dictionary) -> Polygon2D:
	var n := Polygon2D.new()
	n.texture = Donnees.texture(c["decoupe"])
	n.texture_offset = Vector2(n.texture.get_width() / 2.0, 0)       # l'image est déjà en unités du monde
	var points := PackedVector2Array()
	for p in c["points"]:
		points.append(Vector2(float(p[0]) / 2.0 - n.texture_offset.x, float(p[1]) / 2.0))
	n.polygon = points
	return n


## L'ombre d'un personnage, couchée au sol par le feu ou le soleil : sa silhouette, penchée de « vers »
## (en travers, en profondeur) pour chaque unité de haut.
func _projeter(n: Node2D, vers: Array) -> void:
	var o := n.duplicate(0) as Node2D
	for e in o.get_children():
		e.queue_free()
	o.name = "Projetee"
	o.material = null
	o.show_behind_parent = true
	o.modulate = Color(0, 0, 0, 0.42)
	o.transform = Transform2D(Vector2(1, 0), Vector2(-float(vers[0]), -float(vers[1])), Vector2(0, -1))
	n.add_child(o)


## Les lumières de la cinématique n'éclairent que ses images, jamais l'interface ni le monde derrière.
func _eclairable(n: Node) -> void:
	if n is CanvasItem:
		n.light_mask = LUMIERE
	for e in n.get_children():
		_eclairable(e)


## Les bords assombris du tableau, comme au cinéma, par paliers nets.
static func _bords() -> Texture2D:
	if _vignette == null:
		var im := Image.create(240, 114, false, Image.FORMAT_RGBA8)
		var nuit := Donnees.couleur("nuit_1")
		for y in 114:
			for x in 240:
				var d := Vector2((x - 119.5) / 150.0, (y - 56.5) / 87.5).length()
				im.set_pixel(x, y, Color(nuit, snappedf(smoothstep(0.62, 1.12, d), 1.0 / 14.0) * 0.59))
		_vignette = ImageTexture.create_from_image(im)
	return _vignette


## Une vraie lumière (feu, incendie, canon) : elle réchauffe tout ce qui l'entoure, par paliers nets.
func _creer_lumiere(c: Dictionary) -> PointLight2D:
	var n := PointLight2D.new()
	if _halo == null:
		var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var f := clampf(1.0 - Vector2(x - 63.5, y - 63.5).length() / 63.5, 0.0, 1.0)
				f = snappedf(f * f * (3.0 - 2.0 * f), 1.0 / 24.0)
				im.set_pixel(x, y, Color(f, f, f, 1.0))
		_halo = ImageTexture.create_from_image(im)
	n.texture = _halo
	n.color = Donnees.couleur(str(c.get("couleur", "feu_2")))
	n.range_item_cull_mask = LUMIERE
	n.range_layer_min = -512
	n.range_layer_max = 512
	var r := float(c["lumiere"]) / 64.0
	n.scale = Vector2(r, r * float(c.get("ecrase", 1.0)))
	return n


# ------------------------------------------------------------------ dessins
func _dessiner_suite(n: Node2D, images: Array) -> void:
	var l := Donnees.texture(images[0]).get_size().x
	for k in range(-3, 3):
		n.draw_texture(Donnees.texture(images[posmod(k, images.size())]), Vector2(k * l, 0))


## Un halo : quelques disques superposés, qui respirent si « vacille ».
func _dessiner_lueur(n: Node2D, c: Dictionary) -> void:
	var teinte := Donnees.couleur(str(c.get("couleur", "feu_2")))
	var vie := 1.0 + float(c.get("vacille", 0.0)) * (sin(temps * 9.0) * 0.5 + sin(temps * 14.3) * 0.3 + sin(temps * 3.1) * 0.4)
	teinte.a = float(c.get("force", 0.08))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, float(c.get("ecrase", 1.0))))
	for k in 6:
		n.draw_circle(Vector2.ZERO, float(c["lueur"]) * vie * (k + 1) / 6.0, teinte)


## Une tranche de l'image du décor, redessinée un peu plus loin (tout en pixels de l'image).
func _tranche(n: Node2D, tex: Texture2D, zone: Rect2, ecart: Vector2) -> void:
	var source := Rect2(zone.position / 2.0, zone.size / 2.0)
	n.draw_texture_rect_region(tex, Rect2(source.position - Vector2(tex.get_width() / 2.0, 0) + ecart.round() / 2.0, source.size), source)


## Le drapeau peint dans le décor flotte : ses colonnes montent et descendent, de plus en plus loin de la hampe.
## « zone » [x, y, large, haut] en pixels, « ampleur », « sens » (-1 : la hampe est à droite).
func _dessiner_drapeau(n: Node2D, d: Dictionary) -> void:
	var tex := Donnees.texture(d["image"])
	var z: Array = d["zone"]
	var large := int(z[2])
	for x in range(0, large, 2):
		var loin := float(x) / large
		if int(d.get("sens", 1)) < 0:
			loin = 1.0 - loin
		var dy := sin(loin * 7.0 - temps * float(d.get("allure", 6.0))) * float(d["ampleur"]) * minf(1.0, loin * 1.6)
		_tranche(n, tex, Rect2(float(z[0]) + x, float(z[1]), 2, float(z[3])), Vector2(0, dy))


## La foule peinte dans le décor se met en marche : chaque rang (« rangs » : [haut, bas, gauche, droite, largeur d'un
## homme, ampleur], en pixels, du plus loin au plus près) est repris homme par homme, chacun à son pas.
## « chocs » [instant, x, y] : autour d'un boulet qui tombe, les hommes sont jetés de côté, puis les rangs se resserrent.
func _dessiner_foule(n: Node2D, c: Dictionary) -> void:
	var f: Dictionary = c["foule"]
	var tex := Donnees.texture(f["image"])
	var t: float = temps - float(c["_debut"])
	var numero := 0
	for r in f["rangs"]:
		numero += 1
		var large := float(r[4])
		var k := 0
		var x := float(r[2])
		while x < float(r[3]):
			k += 1
			var pas := absf(sin((temps * float(f.get("allure", 1.9)) + (k % 2) * 0.5 + numero * 0.13) * PI))
			var ecart := Vector2(0, -pas * float(r[5]))
			for q in f.get("chocs", []):
				var age := t - float(q[0])
				var loin := Vector2(x - float(q[1]), (float(r[1]) - float(q[2])) * 1.5)
				var force := clampf(1.0 - loin.length() / 95.0, 0.0, 1.0)
				if age > 0.0 and age < 1.6 and force > 0.0:
					ecart += Vector2(signf(loin.x) * 11.0, -7.0) * force * minf(1.0, age * 9.0) * (1.0 - age / 1.6)
			_tranche(n, tex, Rect2(x, float(r[0]), minf(large, float(r[3]) - x), float(r[1]) - float(r[0])), ecart)
			x += large


## Les boulets : « boulets » [instant du tir, durée du vol], de « x, y » à « cible ». On voit où tire le canon.
func _dessiner_boulets(n: Node2D, c: Dictionary) -> void:
	var t: float = temps - float(c["_debut"])
	var cible := Vector2(float(c["cible"][0]) - float(c["x"]), float(c["cible"][1]) - float(c["y"]))
	for b in c["boulets"]:
		var f := (t - float(b[0])) / float(b[1])
		if f <= 0.0 or f >= 1.0:
			continue
		for k in 5:       # le boulet, puis sa traînée
			var g := f - k * 0.045
			if g > 0.3:
				var teinte := Donnees.couleur("nuit_1" if k == 0 else "suie_3")
				teinte.a = 1.0 - k * 0.2
				n.draw_circle((cible * g + Vector2(0, -26.0 * sin(g * PI))).round(), lerpf(2.6, 1.4, f) - k * 0.15, teinte)


## Des bouffées qui montent, grossissent et s'effacent ; leur place ne dépend que du temps.
func _dessiner_fumee(n: Node2D, c: Dictionary) -> void:
	var f: Dictionary = c["fumee"]
	var vie := float(f["vie"])
	var nombre := int(f["n"])
	for k in nombre:
		var age := fposmod(temps / vie + float(k) / nombre, 1.0)
		var tirage := hash(k * 7919 + int(floor(temps / vie + float(k) / nombre)))
		if f.has("une_fois"):       # une seule bouffée, à cet instant de la scène
			age = (temps - float(c["_debut"]) - float(f["une_fois"]) - 0.25 * float(k) / nombre) / vie
			tirage = hash(k * 7919 + int(float(f["une_fois"]) * 100.0))
			if age <= 0.0 or age >= 1.0:
				continue
			age = sqrt(age)
		var ecart := (float(tirage % 1000) / 1000.0 - 0.5) * 2.0
		var teinte := Donnees.couleur(str(f["couleurs"][tirage % f["couleurs"].size()]))
		var fond: bool = f.get("fond", false)       # la bouffée fond en rapetissant, au lieu de pâlir
		teinte.a = float(f.get("force", 0.8)) * (1.0 if fond else (1.0 - age) * minf(1.0, age * 8.0))
		var p := Vector2(float(f["vers"][0]) * age + ecart * float(f["ecart"]) * (0.3 + age), float(f["vers"][1]) * age)
		var r := lerpf(float(f["rayon"][0]), float(f["rayon"][1]), age)
		if fond:
			r *= minf(1.0, minf(age * 6.0, (1.0 - age) * 2.5))
		var taille := clampi(roundi(r) - 1, 0, 17)      # une forme par grosseur : jamais de pixel agrandi
		n.draw_texture_rect_region(Donnees.texture(BOUFFEES), Rect2((p * 2.0).round() / 2.0 - Vector2(21, 21), Vector2(42, 42)), Rect2(taille * 42, (tirage / 7 % 4) * 42, 42, 42), teinte)


## Un tirage de 0 à 1, toujours le même pour les mêmes nombres.
static func _tirage(k: int, sel: int) -> float:
	return float(hash(k * 7919 + sel * 104729) % 10007) / 10007.0


## Braises, poussière dorée, neige, étincelles, passants, oiseaux au loin : des points qui dérivent
## dans une « zone » (large, haute), en suivant « vers » pendant leur « vie ».
func _dessiner_grains(n: Node2D, g: Dictionary) -> void:
	var vie := float(g["vie"])
	for k in int(g["n"]):
		var age := fposmod(temps / vie + _tirage(k, 1), 1.0)
		var tour := int(floor(temps / vie + _tirage(k, 1)))
		var p := Vector2((_tirage(k + tour * 131, 2) - 0.5) * float(g["zone"][0]), (_tirage(k + tour * 131, 3) - 0.5) * float(g["zone"][1]))
		p += Vector2(float(g["vers"][0]), float(g["vers"][1])) * age * (0.6 + 0.8 * _tirage(k, 4))
		p.x += sin(temps * (1.0 + _tirage(k, 5)) + k) * float(g.get("flotte", 0.0))
		var teinte := Donnees.couleur(str(g["couleurs"][hash(k) % g["couleurs"].size()]))
		teinte.a = float(g.get("force", 1.0)) * minf(1.0, minf(age * 6.0, (1.0 - age) * 3.0))
		var t := float(g.get("taille", 1.0)) * (0.5 if _tirage(k, 6) < 0.6 else 1.0)
		n.draw_rect(Rect2((p * 2.0).round() / 2.0, Vector2(t * float(g.get("trait", 1.0)), t)), teinte)


## Un rang d'herbes ou d'épis qui se couchent sous le vent, brin par brin.
func _dessiner_herbes(n: Node2D, h: Dictionary) -> void:
	var teintes: Array = h["couleurs"].map(func(t): return Donnees.couleur(str(t)))
	var nombre := int(h["n"])
	for k in nombre:
		var x := (float(k) / nombre - 0.5 + (_tirage(k, 1) - 0.5) * 0.02) * float(h["large"])
		var y := _tirage(k, 2) * float(h.get("epais", 4.0))
		var haut := lerpf(float(h["haut"][0]), float(h["haut"][1]), _tirage(k, 3))
		var vent := (sin(temps * 1.7 - x * 0.035) + 0.5 * sin(temps * 3.1 + x * 0.09)) * float(h.get("vent", 0.12)) + (_tirage(k, 4) - 0.5) * 0.3
		var base: int = hash(k) % maxi(1, teintes.size() - 2)
		var pas := haut / 6.0
		for j in 6:
			var f := (j + 1) / 6.0
			var q := Vector2(x + vent * haut * f * f, y - haut * f)
			n.draw_rect(Rect2((q * 2.0).round() / 2.0, Vector2(0.5 if j < 5 or not h.get("epi", false) else 1.5, ceilf(pas) + 0.5)), teintes[base + (1 if j > 2 else 0) + (1 if j > 4 else 0)])


## La lumière du soleil en faisceaux, qui glissent et respirent.
func _dessiner_rayons(n: Node2D, r: Dictionary) -> void:
	var teinte := Donnees.couleur(str(r.get("couleur", "ciel_4")))
	var nombre := int(r["n"])
	for k in nombre:
		var a := deg_to_rad(lerpf(float(r["angles"][0]), float(r["angles"][1]), (k + _tirage(k, 1)) / nombre) + sin(temps * 0.25 + k) * 1.5)
		var l := deg_to_rad(float(r.get("large", 3.0)) * (0.5 + _tirage(k, 2)))
		teinte.a = float(r.get("force", 0.08)) * (0.6 + 0.4 * sin(temps * (0.5 + 0.4 * _tirage(k, 3)) + k * 2.0))
		var d := float(r["long"])
		n.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - l) * d, Vector2.from_angle(a + l) * d]), teinte)


## La lueur brève d'un coup de canon ou d'une étincelle, aux instants « eclats » de la scène.
func _dessiner_eclats(n: Node2D, c: Dictionary) -> void:
	var f := _eclat(c)
	if f <= 0.0:
		return
	var teinte := Donnees.couleur(str(c.get("couleur", "ampoule_2")))
	var r := float(c["rayon"])
	for k in 5:
		teinte.a = 0.16 * f
		n.draw_circle(Vector2.ZERO, r * (k + 1) / 5.0 * (1.2 - 0.2 * f), teinte)
	if c.get("langue", 0.0) != 0.0:       # la flamme qui sort de la bouche
		var l := float(c["langue"]) * f
		teinte = Donnees.couleur("feu_2")
		n.draw_colored_polygon(PackedVector2Array([Vector2(0, -r * 0.09), Vector2(l * 0.5, -r * 0.16), Vector2(l, 0), Vector2(l * 0.5, r * 0.16), Vector2(0, r * 0.09)]), teinte)
		n.draw_circle(Vector2(l * 0.12, 0), r * 0.12, Donnees.couleur("blanc_chaud"))


## Force (de 1 à 0) du dernier éclat d'une couche.
func _eclat(c: Dictionary) -> float:
	var t: float = temps - float(c["_debut"])
	var f := 0.0
	for a in c["eclats"]:
		if t >= float(a):
			f = maxf(f, 1.0 - (t - float(a)) / float(c.get("dure", 0.35)))
	return f


# ------------------------------------------------------------------ mise en place
func placer(e: Vector2) -> void:
	size = e
	var reste := maxf(0.0, e.y - HAUTEUR - BANDE_HAUT - BANDE_BAS)
	var l := minf(e.x, LARGEUR_MAX)
	_tableau.size = Vector2(l, HAUTEUR)
	_tableau.position = Vector2((e.x - l) / 2, BANDE_HAUT + reste / 2).round()
	for p in _plans:
		p["vue"].size = _tableau.size
	_voile.size = _tableau.size
	_cadre.size = _tableau.size
	var bas := _tableau.position.y + HAUTEUR
	_titre.position = Vector2((e.x - _titre.size.x) / 2, _tableau.position.y + 2).round()
	_credit.size = Vector2(l, 18)
	_credit.position = Vector2(_tableau.position.x, bas - 21)
	_passer.position = Vector2(_tableau.position.x + l - _passer.size.x - 6, bas + 2).round()
	_demarrer.position = Vector2(_tableau.position.x + l - _demarrer.size.x - 6, bas + 1).round()
	if _langues:
		_langues.position = Vector2(_tableau.position.x + 6, bas + 1).round()
		_choix_langue.position = Vector2(_langues.position.x, bas - _choix_langue.size.y - 4).round()
	var marge := maxf(_passer.size.x, _demarrer.size.x) + 12.0
	_sous_titre.size = Vector2(l - 2 * marge, BANDE_BAS)
	_sous_titre.position = Vector2(_tableau.position.x + marge, bas - 2)
	_decoupes.clear()
	_montrer()


## Première partie : la langue se choisit dès la cinématique, en bas à gauche (Axel, 28/12). Ensuite, dans
## les Réglages : une partie déjà commencée s'y rouvre telle quelle.
func _poser_langues() -> void:
	if not choix_langue:
		return
	_langues = Button.new()
	_langues.name = "Langues"
	_langues.text = Langue.CHOIX[Langue.code]
	_langues.icon = Donnees.texture("ui/reglages/langue.png")
	_langues.add_theme_font_size_override("font_size", 10)
	_langues.focus_mode = Control.FOCUS_NONE
	_langues.custom_minimum_size = Vector2(36, 24)
	add_child(_langues)
	_langues.reset_size()
	_choix_langue = VBoxContainer.new()
	_choix_langue.add_theme_constant_override("separation", 3)
	_choix_langue.visible = false
	add_child(_choix_langue)
	for l in Langue.CHOIX:
		var b := Button.new()
		b.name = l
		b.text = Langue.CHOIX[l]
		b.disabled = l == Langue.code
		b.add_theme_font_size_override("font_size", 11)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(90, 24)
		b.pressed.connect(func(): hud.partie.changer_langue(l))
		_choix_langue.add_child(b)
	_choix_langue.reset_size()
	_langues.pressed.connect(func(): _choix_langue.visible = not _choix_langue.visible)


# ------------------------------------------------------------------ récit
func monde_pret() -> void:
	voulu = 1.0


## Le bouton « Passer » mène à la dernière scène, celle du titre, où le monde finit de se construire.
func passer() -> void:
	var fin: float = scenes[-1]["debut"]
	if temps >= fin:
		return
	_voix.stop()
	temps = fin
	_ligne = _ligne_a(fin)
	while _prochain_son < _sons.size() and _sons[_prochain_son]["a"] < fin:
		_prochain_son += 1
	_saut = 1.0
	_montrer()


## Le bouton « Démarrer » (demande d'Axel du 22/12) : la dernière scène attend le joueur, c'est lui qui lance la partie.
func demarrer() -> void:
	if part >= 1.0 or voulu < 1.0 or temps < scenes[-1]["debut"]:
		return
	part = 1.0
	_demarrer.visible = false
	set_process_unhandled_key_input(false)
	Sons.interface("ouvrir")
	_taire()
	fini.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event.is_action("ui_accept") or event.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()
		if temps < scenes[-1]["debut"]:
			passer()
		else:
			demarrer()


func _process(delta: float) -> void:
	if part >= 1.0:
		return
	# une image longue (le monde se construit) ne fait pas sauter le récit ; après la fin, la dernière scène vit toujours
	if _chauffe < scenes.size():
		_chauffer()
		return
	_preparer_sons()
	temps += minf(delta, 0.1)
	_saut = maxf(0.0, _saut - minf(delta, 0.1) / 0.7)
	part = minf(temps / duree, 0.99)
	Souffle.budget_ms = float(_reg["construction_ms"][0 if temps < scenes[-1]["debut"] else 1])
	_dire()
	_bruiter()
	_montrer()


## Sous le noir du début, chaque scène est peinte une fois : ses images et ses effets arrivent sur la carte graphique
## maintenant, et non au moment où elle apparaît.
func _chauffer() -> void:
	var s: Dictionary = scenes[_chauffe]
	var garde := temps
	temps = (s["debut"] + s["fin"]) / 2.0
	_montrer()
	_voile.color = Color.BLACK
	_titre.visible = false
	_credit.visible = false
	_sous_titre.visible = false
	temps = garde
	_chauffe += 1


## Décoder un son bloque l'image, surtout une musique : on le fait à la coupure d'un plan (noir ou éclair), où une
## courte attente ne se voit pas, pour ce qui s'entend jusqu'à la coupure suivante. La plus lourde musique attend un noir.
func _preparer_sons() -> void:
	var i := scenes.find(_scene_a(temps))
	if i <= _entendu:
		return
	var fin := i + 1
	while fin < scenes.size() and scenes[fin]["decl"].get("entree", "noir") == "fondu":
		fin += 1
	_entendu = fin - 1
	var de: float = scenes[i]["debut"]
	var a: float = scenes[fin]["debut"] if fin < scenes.size() else duree
	for l in lignes:
		if l["debut"] >= de and l["debut"] < a:
			_preparer_flux("res://assets/audio/voix/%s.ogg" % l["son"])
	var noir := i + 1        # les musiques, elles, se décodent toutes au dernier noir qui les précède
	while noir < scenes.size() and scenes[noir]["decl"].get("entree", "noir") != "noir":
		noir += 1
	for m in musiques:
		if scenes[i]["decl"].get("entree", "noir") == "noir" and m["debut"] >= de and (noir == scenes.size() or m["debut"] < scenes[noir]["debut"]):
			_preparer_flux("res://assets/audio/cinematique/%s.ogg" % m["fichier"])
	for b in _sons:
		if b["a"] >= de and b["a"] < a:
			Sons.preparer(b["son"])
	for k in range(i, fin):
		for id in scenes[k]["decl"].get("boucles", {}):
			Sons.preparer_flux(Sons.flux_ambiance(id))


func _preparer_flux(chemin: String) -> void:
	if ResourceLoader.exists(chemin):
		if not _flux.has(chemin):
			_flux[chemin] = load(chemin)
		Sons.preparer_flux(_flux[chemin])


func _dire() -> void:
	var i := _ligne_a(temps)
	if i <= _ligne:
		return
	_ligne = i
	var chemin := "res://assets/audio/voix/%s.ogg" % lignes[i]["son"]
	if ResourceLoader.exists(chemin):
		_voix.stream = load(chemin)
		_voix.play()


## La dernière phrase commencée à l'instant t (-1 : aucune).
func _ligne_a(t: float) -> int:
	var i := -1
	for l in lignes:
		if t >= l["debut"]:
			i += 1
	return i


func _bruiter() -> void:
	while _prochain_son < _sons.size() and temps >= _sons[_prochain_son]["a"]:
		var b: Dictionary = _sons[_prochain_son]
		Sons.jouer(b["son"], null, b["db"])
		_prochain_son += 1
	var voulues: Dictionary = _scene_a(temps)["decl"].get("boucles", {})
	for id in voulues:
		if not _boucles.has(id):
			var j := AudioStreamPlayer.new()
			j.bus = "Bruits"
			j.stream = Sons.flux_ambiance(id)
			j.volume_db = -60.0
			add_child(j)
			j.play()
			_boucles[id] = j
	_jouer_musique()
	for id in _boucles:
		var j: AudioStreamPlayer = _boucles[id]
		var cible := db_to_linear(float(voulues[id])) if voulues.has(id) else 0.0
		j.volume_db = linear_to_db(maxf(0.001, move_toward(db_to_linear(j.volume_db), cible, get_process_delta_time() * 0.6)))


## La musique n'est là qu'à certains moments (« musiques ») : elle entre et s'efface sous la voix.
func _jouer_musique() -> void:
	var m := {}
	for x in musiques:
		if temps >= x["debut"] and temps < x["fin"]:
			m = x
	if m.is_empty():
		_musique.stop()
		return
	if _musique.stream == null or _musique.get_meta("de", "") != m["fichier"]:
		var chemin := "res://assets/audio/cinematique/%s.ogg" % m["fichier"]
		if not ResourceLoader.exists(chemin):
			return
		_musique.stream = load(chemin)
		_musique.set_meta("de", m["fichier"])
		_musique.play(m["depuis"] + temps - m["debut"])
	var f := minf(clampf((temps - m["debut"]) / m["monte"], 0.0, 1.0), clampf((m["fin"] - temps) / m["descend"], 0.0, 1.0))
	var retrait := 0.0       # la musique s'efface juste avant que le conteur parle, et revient après
	for l in lignes:
		if temps > l["debut"] - 0.4 and temps < l["fin"]:
			retrait = m["sous_voix"]
	_retrait = move_toward(_retrait, retrait, get_process_delta_time() * (40.0 if retrait > _retrait else 14.0))
	_musique.volume_db = m["db"] - _retrait + linear_to_db(maxf(0.001, f))


## Fin ou saut : la voix et les ambiances s'effacent avec l'image.
func _taire() -> void:
	for j in _boucles.values() + [_voix, _musique]:
		create_tween().tween_property(j, "volume_db", -60.0, 0.45)


func _scene_a(t: float) -> Dictionary:
	var r: Dictionary = scenes[0]
	for s in scenes:
		if t >= s["debut"]:
			r = s
	return r


# ------------------------------------------------------------------ image
## Pose toute l'image à l'instant temps.
func _montrer() -> void:
	var i := scenes.find(_scene_a(temps))
	var s: Dictionary = scenes[i]
	var t: float = temps - s["debut"]
	var entree: String = s["decl"].get("entree", "noir")
	for k in scenes.size():
		var vue: bool = k == i or (k == i - 1 and entree == "fondu" and t < FONDU)
		if vue and k < i and _saut > 0.0:
			vue = false
		scenes[k]["noeud"].visible = vue
		if vue:
			_poser_scene(scenes[k], _plans[k % 2]["vue"])
	for k in 2:
		var vue: bool = k == i % 2 or (i > 0 and scenes[i - 1]["noeud"].visible)
		_plans[k]["vue"].visible = vue
		_plans[k]["vue"].modulate = Color.WHITE
		_plans[k]["atelier"].render_target_update_mode = SubViewport.UPDATE_ALWAYS if vue else SubViewport.UPDATE_DISABLED
	var image: TextureRect = _plans[i % 2]["vue"]
	_tableau.move_child(image, 1)       # par-dessus la scène qui s'efface
	_voile.color = Color(0, 0, 0, 0)
	match entree:
		"fondu":
			image.modulate.a = clampf(t / FONDU, 0.0, 1.0)
		"eclair":
			_voile.color = Donnees.couleur("blanc_chaud")
			var k := clampf(1.0 - t / ECLAIR, 0.0, 1.0)
			_voile.color.a = pow(k, 4.0)
			image.modulate = Color(1 + 2.6 * k, 1 + 2.4 * k, 1 + 2.0 * k)      # l'image est surexposée, jamais grisée
		_:
			_voile.color.a = clampf(1.0 - t / float(s["decl"].get("duree_entree", 1.0)), 0.0, 1.0)
	# avant une scène qui s'ouvre sur le noir, la précédente s'y éteint
	if i + 1 < scenes.size() and scenes[i + 1]["decl"].get("entree", "noir") == "noir":
		var reste: float = scenes[i + 1]["debut"] - temps
		if reste < 0.6:
			_voile.color = Color(0, 0, 0, clampf(1.0 - reste / 0.6, 0.0, 1.0))
	if _saut > 0.0:       # on vient de passer : la dernière scène sort du noir
		_voile.color = Color(0, 0, 0, _saut)
	_passer.visible = i + 1 < scenes.size()
	_demarrer.visible = not _passer.visible and voulu >= 1.0
	var titre: Dictionary = s["decl"].get("titre", {})
	_titre.visible = not titre.is_empty()
	_credit.visible = _titre.visible
	if _titre.visible:
		_titre.modulate.a = clampf((t - float(titre["a"])) / 1.2, 0.0, 1.0)
		_credit.modulate.a = _titre.modulate.a
	var l := _ligne_a(temps)
	_sous_titre.visible = l >= 0 and temps < lignes[l]["fin"] + 0.35
	if _sous_titre.visible:
		_sous_titre.text = _morceau(l)


## Ce qui se lit de la phrase l à l'instant temps : une phrase longue passe en plusieurs fois, au rythme de la voix.
func _morceau(l: int) -> String:
	if not _decoupes.has(l):
		_decoupes[l] = _pages(lignes[l]["texte"].replace("...", "…"))
	var pages: Array = _decoupes[l]
	var total := 0.0
	for p in pages:
		total += p.length()
	var lu: float = (temps - lignes[l]["debut"]) / maxf(0.1, lignes[l]["fin"] - lignes[l]["debut"]) * total
	for p in pages:
		lu -= p.length()
		if lu < 0.0:
			return p
	return pages[-1]


## Coupe un texte trop long pour une ligne, vers le milieu et de préférence après une ponctuation.
func _pages(texte: String) -> Array:
	var police := _sous_titre.get_theme_font("font")
	var taille := _sous_titre.get_theme_font_size("font_size")
	var large := func(t: String) -> float: return police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var tout: float = large.call(texte)
	if tout <= _sous_titre.size.x - 8.0:
		return [texte]
	var coupe := -1
	var mieux := INF
	var i := 0
	for m in Langue.morceaux(texte):
		i += m.length()
		if i >= texte.length() or texte[i] in "!?:;":
			continue
		var fin := texte.left(i).strip_edges()
		var ecart: float = absf(2.0 * large.call(fin) - tout)
		if not fin[-1] in ",.…!?，。！？、":
			ecart += tout * 0.4
		if ecart < mieux:
			mieux = ecart
			coupe = i
	if coupe < 0:
		return [texte]
	return _pages(texte.left(coupe).strip_edges()) + _pages(texte.substr(coupe))


## La caméra : « zoom » [au début, à la fin] autour du « point » visé, puis les « secousses ».
func _cadrer(s: Dictionary, vue: TextureRect, t: float, longueur: float) -> void:
	var cam: Dictionary = s["decl"].get("camera", {})
	var f := smoothstep(0.0, 1.0, t / (longueur + FONDU)) if cam.get("douce", true) else clampf(t / (longueur + FONDU), 0.0, 1.0)
	var z := 1.0
	var vise := Vector2(0, HAUTEUR / 2)
	if not cam.is_empty():
		z = lerpf(float(cam["zoom"][0]), float(cam["zoom"][1]), f)
		var p: Array = cam.get("point", [0, HAUTEUR / 2])
		vise = Vector2(float(p[0]), float(p[1]))
		if cam.has("point_fin"):
			vise = vise.lerp(Vector2(float(cam["point_fin"][0]), float(cam["point_fin"][1])), f)
	var tremble := Vector2.ZERO
	for q in cam.get("secousses", []):
		var age := t - float(q["a"])
		if age >= 0.0 and age < float(q["duree"]):
			var force := float(q["force"]) * (1.0 - age / float(q["duree"]))
			tremble += Vector2(sin(temps * 71.0), cos(temps * 53.0)) * force
	z = maxf(z, _tableau.size.x / float(_reg["largeur_decor"]))      # écran large : le décor couvre toujours l'image
	# le point visé reste à sa place dans le tableau : rien ne découvre le vide au bord
	var lieu := Vector2(_tableau.size.x / 2 + vise.x * (1.0 - z), vise.y * (1.0 - z)) + tremble
	var demi := float(_reg["largeur_decor"]) * z / 2.0
	lieu = Vector2(clampf(lieu.x, _tableau.size.x - demi, demi), clampf(lieu.y, HAUTEUR * (1.0 - z), 0.0))
	vue.material.set_shader_parameter("lieu", lieu)
	vue.material.set_shader_parameter("zoom", z)
	vue.material.set_shader_parameter("tableau", _tableau.size)


## Un personnage qui enchaîne plusieurs gestes : « etapes », [instant, x, y, animation, taille éventuelle] chacune. Il va
## d'une place à la suivante (un chemin suivi pas à pas), et joue l'animation de la dernière étape commencée.
func _suivre_etapes(n: AnimatedSprite2D, etapes: Array, t: float) -> Vector2:
	var k := 0
	while k + 1 < etapes.size() and t >= float(etapes[k + 1][0]):
		k += 1
	var e: Array = etapes[k]
	if n.animation != e[3]:
		n.play(e[3])
	var p := Vector2(float(e[1]), float(e[2]))
	var taille := float(e[4]) if e.size() > 4 else 1.0
	if k + 1 < etapes.size():
		var s: Array = etapes[k + 1]
		var f := clampf((t - float(e[0])) / (float(s[0]) - float(e[0])), 0.0, 1.0)
		p = p.lerp(Vector2(float(s[1]), float(s[2])), f)
		if e.size() > 4 and s.size() > 4:
			taille = lerpf(taille, float(s[4]), f)
	if e.size() > 4:
		n.scale = Vector2(taille, taille)
	return p


func _jouer_une_fois(n: AnimatedSprite2D, instants: Array, t: float) -> void:
	n.pause()
	n.visible = false
	for a in instants:
		var k := int(floorf((t - float(a)) * n.sprite_frames.get_animation_speed(n.animation)))
		if k >= 0 and k < n.sprite_frames.get_frame_count(n.animation):
			n.visible = true
			n.frame = k


func _poser_scene(s: Dictionary, vue: TextureRect) -> void:
	var t: float = temps - s["debut"]
	var longueur: float = s["fin"] - s["debut"]
	_cadrer(s, vue, t, longueur)
	for couche in s["couches"]:
		var c: Dictionary = couche["decl"]
		var n: Node2D = couche["noeud"]
		var de := float(c.get("de", 0.0))
		var a := float(c.get("a", longueur + FONDU))
		var f := clampf((t - de) / (a - de), 0.0, 1.0)
		if c.get("doux", false):
			f = smoothstep(0.0, 1.0, f)
		if c.has("elan"):        # départ lent, de plus en plus vite (la fusée)
			f = pow(f, float(c["elan"]))
		var p := Vector2(float(c.get("x", 0)), float(c.get("y", 0)))
		if c.has("vers"):
			p = p.lerp(Vector2(float(c["vers"][0]), float(c["vers"][1])), f)
		if c.has("etapes"):
			p = _suivre_etapes(n, c["etapes"], t)
		n.position = (p * 2.0 * _finesse).round() / (2.0 * _finesse)
		if c.has("echelle"):
			var e = c["echelle"]
			var k: float = lerpf(float(e[0]), float(e[1]), f) if e is Array else float(e)
			n.scale = Vector2(k, k)
		n.modulate = Color(str(c["teinte"])) if c.has("teinte") else Color.WHITE
		if c.has("teinte_fin"):
			n.modulate = n.modulate.lerp(Color(str(c["teinte_fin"])), f)
		if c.has("opacite"):
			n.modulate.a = lerpf(float(c["opacite"][0]), float(c["opacite"][1]), f)
		if c.has("parait"):
			n.modulate.a *= clampf((t - float(c["parait"])) / 0.5, 0.0, 1.0)
		if c.has("disparait"):
			n.modulate.a *= clampf(1.0 - (t - float(c["disparait"])) / 0.5, 0.0, 1.0)
		if c.has("tourne"):
			n.rotation_degrees = lerpf(float(c["tourne"][0]), float(c["tourne"][1]), f) if c["tourne"] is Array else float(c["tourne"])
		if c.has("balance"):          # [ampleur, tours par seconde, décalage] : une troupe en marche
			n.position.y -= absf(sin((temps * float(c["balance"][1]) + float(c["balance"][2])) * PI)) * float(c["balance"][0])
		if c.has("recul"):            # [instants, distance] : le canon saute en arrière, puis revient
			for tir in c["recul"][0]:
				var q := t - float(tir)
				if q > 0.0 and q < 0.9:
					n.position.x -= float(c["recul"][1]) * minf(1.0, q * 14.0) * (1.0 - q / 0.9)
		if c.has("lumiere"):
			var vie := 1.0 + float(c.get("vacille", 0.0)) * (sin(temps * 9.0) * 0.5 + sin(temps * 14.3) * 0.3 + sin(temps * 3.1) * 0.4)
			n.energy = float(c.get("force", 1.0)) * vie * n.modulate.a * (_eclat(c) if c.has("eclats") else 1.0)
		if n is AnimatedSprite2D and c.has("humain") and not c.has("etapes"):
			var anim: String = c["anim"] if t < a or not c.has("puis") else c["puis"]
			if n.animation != anim:
				n.play(anim)
			n.speed_scale = float(c.get("allure", 1.0))
		if couche.has("trajet"):
			var marche: bool = _marche(n.animation) and couche["trajet"].size() > 1
			if marche:                # l'image suit le sol parcouru, jamais l'horloge
				var images: int = n.sprite_frames.get_frame_count(n.animation)
				var tour: float = _sol_a(couche["trajet"], t) / _foulee(c) * images + float(c.get("decale", 0.0))
				if n.is_playing():
					n.pause()
				n.frame = posmod(int(floorf(tour)), images)
			elif not n.is_playing():
				n.play()
			n.visible = n.modulate.a > 0.0
			if couche.has("gens"):
				_eclairer(couche)
			if couche.has("traces") and absf(temps - float(couche.get("trace", -1.0))) > 0.06:
				couche["traces"].queue_redraw()
				couche["trace"] = temps
		if c.has("une_fois"):         # une animation jouée une seule fois à chacun de ces instants (tir, explosion)
			_jouer_une_fois(n, c["une_fois"], t)
		if n is AnimatedSprite2D and n.has_node("Projetee"):
			var o: AnimatedSprite2D = n.get_node("Projetee")
			o.animation = n.animation
			o.set_frame_and_progress(n.frame, n.frame_progress)
		for cle in DESSINEES:
			if c.has(cle):
				if absf(temps - float(couche.get("peint", -1.0))) > 0.03:       # une fumée n'a pas besoin de 60 dessins par seconde
					n.queue_redraw()
					couche["peint"] = temps
