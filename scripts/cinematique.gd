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
const ECLAIR := 0.7
const BOUFFEES := preload("res://assets/cinematique/bouffees.png")
const DESSINEES := ["lueur", "fumee", "grains", "herbes", "rayons", "eclats"]
const LUMIERE := 1 << 8         # calque de lumière réservé à la cinématique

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
var _voile: ColorRect           # noir ou éclair, entre deux scènes
var _sous_titre: Label
var _titre: TextureRect         # le logo, au pixel fin
var _credit: Label
var _passer: Button
var _voix: AudioStreamPlayer
var _ligne := -1                # la phrase en cours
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
	for s in scenes:
		_creer_scene(s)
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
	_titre.texture = Donnees.texture(str(_reg["logo"]))
	_titre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_titre.stretch_mode = TextureRect.STRETCH_SCALE
	_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titre.size = _titre.texture.get_size()
	_titre.tooltip_text = str(_reg["titre"])
	add_child(_titre)
	_credit = _texte(9, "blanc_chaud")
	_credit.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	_credit.add_theme_constant_override("outline_size", 4)
	_credit.text = str(_reg["credit"][_genre])
	_sous_titre = _texte(11, "ciel_4")
	_sous_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sous_titre.add_theme_constant_override("line_spacing", -3)      # deux lignes tiennent dans la bande
	_passer = Button.new()
	_passer.name = "Passer"
	_passer.icon = Donnees.texture("ui/icone_vitesse.png")
	_passer.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_passer.tooltip_text = str(_reg["passer"])
	_passer.focus_mode = Control.FOCUS_NONE
	_passer.custom_minimum_size = Vector2(36, 24)
	_passer.visible = false
	_passer.pressed.connect(passer)
	add_child(_passer)
	_passer.reset_size()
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


# ------------------------------------------------------------------ déroulé
## Les instants de chaque phrase, scène et son, déduits des durées de la voix.
func _ecrire_deroule() -> void:
	var durees: Dictionary = Donnees.cinematique_voix["durees"]
	var t := float(_reg["attente"])
	var debuts := {}
	var fins := {}
	for l in _reg["lignes"]:
		var accorde: bool = l["texte"] is Dictionary
		var son: String = l["id"] + "_" + _genre       # une phrase commune peut avoir sa prise à part
		if not durees.has(son):
			son = l["id"]
		var d := float(durees[son])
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


func _creer_scene(s: Dictionary) -> void:
	var n := Node2D.new()
	n.visible = false
	_tableau.add_child(n)
	s["noeud"] = n
	for c in s["decl"]["couches"]:
		c["_debut"] = s["debut"]
		s["couches"].append({"decl": c, "noeud": _creer_couche(n, c)})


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
	elif c.has("humain"):
		n = _creer_humain(c)
	elif c.has("bete"):
		n = FabriqueSprites.creer(Donnees.objets[c["bete"]]["sprite"])
		n.play(c.get("anim", "marche"))
	elif c.has("flammes"):
		var f: Dictionary = Donnees.flammes["types"][c["flammes"]]
		n = FabriqueSprites.creer({"feuille": f["feuille"], "cadre": f["cadre"],
			"animations": {"feu": {"ligne": 0, "frames": f["frames"], "fps": f["fps"]}}})
	elif c.has("anime"):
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
	_eclairable(n)
	return n


func _creer_humain(c: Dictionary) -> AnimatedSprite2D:
	var sp: AnimatedSprite2D
	if c["humain"] is String and c["humain"] == "heros":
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
		n.draw_texture_rect_region(BOUFFEES, Rect2((p * 2.0).round() / 2.0 - Vector2(21, 21), Vector2(42, 42)), Rect2(taille * 84, (tirage / 7 % 4) * 84, 84, 84), teinte)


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
	_voile.size = _tableau.size
	_cadre.size = _tableau.size
	var bas := _tableau.position.y + HAUTEUR
	_titre.position = Vector2((e.x - _titre.size.x) / 2, _tableau.position.y + 2).round()
	_credit.size = Vector2(l, 14)
	_credit.position = Vector2(_tableau.position.x, bas - 17)
	_passer.position = Vector2(_tableau.position.x + l - _passer.size.x - 6, bas + 2).round()
	var marge := _passer.size.x + 12.0
	_sous_titre.size = Vector2(l - 2 * marge, BANDE_BAS)
	_sous_titre.position = Vector2(_tableau.position.x + marge, bas)
	_montrer()


# ------------------------------------------------------------------ récit
func monde_pret() -> void:
	voulu = 1.0
	_passer.visible = true


func passer() -> void:
	if voulu >= 1.0:
		part = 1.0
		_taire()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event.is_action("ui_accept") or event.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()
		passer()


func _process(delta: float) -> void:
	if part >= 1.0:
		return
	# une image longue (le monde se construit) ne fait pas sauter le récit
	temps = minf(temps + minf(delta, 0.1), duree)
	part = temps / duree
	if voulu < 1.0:
		part = minf(part, 0.99)      # le monde n'est pas prêt : la dernière image attend
	_dire()
	_bruiter()
	_montrer()
	if part >= 1.0:
		_taire()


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
		scenes[k]["noeud"].visible = vue
		if vue:
			scenes[k]["noeud"].modulate.a = 1.0
			_poser_scene(scenes[k])
	_voile.color = Color(0, 0, 0, 0)
	match entree:
		"fondu":
			s["noeud"].modulate.a = clampf(t / FONDU, 0.0, 1.0)
		"eclair":
			_voile.color = Donnees.couleur("ciel_4")
			_voile.color.a = pow(clampf(1.0 - t / ECLAIR, 0.0, 1.0), 1.5)
		_:
			_voile.color.a = clampf(1.0 - t / float(s["decl"].get("duree_entree", 1.0)), 0.0, 1.0)
	# avant une scène qui s'ouvre sur le noir, la précédente s'y éteint
	if i + 1 < scenes.size() and scenes[i + 1]["decl"].get("entree", "noir") == "noir":
		var reste: float = scenes[i + 1]["debut"] - temps
		if reste < 0.6:
			_voile.color = Color(0, 0, 0, clampf(1.0 - reste / 0.6, 0.0, 1.0))
	var titre: Dictionary = s["decl"].get("titre", {})
	_titre.visible = not titre.is_empty()
	_credit.visible = _titre.visible
	if _titre.visible:
		_titre.modulate.a = clampf((t - float(titre["a"])) / 1.2, 0.0, 1.0)
		_credit.modulate.a = _titre.modulate.a
	var l := _ligne_a(temps)
	_sous_titre.visible = l >= 0 and temps < lignes[l]["fin"] + 0.35
	if _sous_titre.visible:
		_sous_titre.text = lignes[l]["texte"].replace("...", "…")


## La caméra : « zoom » [au début, à la fin] autour du « point » visé, puis les « secousses ».
func _cadrer(s: Dictionary, t: float, longueur: float) -> void:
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
	s["noeud"].scale = Vector2(z, z)
	# le point visé reste à sa place dans le tableau : rien ne découvre le vide au bord
	var lieu := Vector2(_tableau.size.x / 2 + vise.x * (1.0 - z), vise.y * (1.0 - z)) + tremble
	var demi := float(_reg["largeur_decor"]) * z / 2.0
	lieu = Vector2(clampf(lieu.x, _tableau.size.x - demi, demi), clampf(lieu.y, HAUTEUR * (1.0 - z), 0.0))
	s["noeud"].position = (lieu * 2.0).round() / 2.0


## Un personnage qui enchaîne plusieurs gestes : « etapes », [instant, x, y, animation] chacune. Il va d'une place à la
## suivante, et joue l'animation de la dernière étape commencée.
func _suivre_etapes(n: AnimatedSprite2D, etapes: Array, t: float) -> Vector2:
	var k := 0
	while k + 1 < etapes.size() and t >= float(etapes[k + 1][0]):
		k += 1
	var e: Array = etapes[k]
	if n.animation != e[3]:
		n.play(e[3])
	var p := Vector2(float(e[1]), float(e[2]))
	if k + 1 < etapes.size():
		var s: Array = etapes[k + 1]
		p = p.lerp(Vector2(float(s[1]), float(s[2])), clampf((t - float(e[0])) / (float(s[0]) - float(e[0])), 0.0, 1.0))
	return p


func _poser_scene(s: Dictionary) -> void:
	var t: float = temps - s["debut"]
	var longueur: float = s["fin"] - s["debut"]
	_cadrer(s, t, longueur)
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
		n.position = (p * 2.0).round() / 2.0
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
		if n is AnimatedSprite2D and n.has_node("Projetee"):
			var o: AnimatedSprite2D = n.get_node("Projetee")
			o.animation = n.animation
			o.set_frame_and_progress(n.frame, n.frame_progress)
		for cle in DESSINEES:
			if c.has(cle):
				n.queue_redraw()
