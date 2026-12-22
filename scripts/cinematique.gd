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

var hud: CanvasLayer            # pour son thème
var personne: Dictionary = {}
var voulu := 0.0                # part du monde construite (1 : prêt)
var part := 0.0                 # part racontée (1 : la partie peut commencer)
var temps := 0.0
var duree := 1.0
var lignes: Array = []          # {"id", "texte", "son", "debut", "fin"}
var scenes: Array = []          # {"decl", "debut", "fin", "noeud", "couches"}

var _reg: Dictionary
var _genre := "homme"
var _tableau: Control
var _voile: ColorRect           # noir ou éclair, entre deux scènes
var _sous_titre: Label
var _titre: Label
var _credit: Label
var _passer: Button
var _voix: AudioStreamPlayer
var _ligne := -1                # la phrase en cours
var _boucles: Dictionary = {}   # ambiance -> lecteur
var _sons: Array = []           # {"a", "son", "db"} dans l'ordre
var _prochain_son := 0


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
	_voile = ColorRect.new()
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tableau.add_child(_voile)
	_titre = _texte(34, "sable_3")
	_titre.text = str(_reg["titre"])
	_titre.add_theme_color_override("font_shadow_color", Donnees.couleur("nuit_1"))
	_titre.add_theme_constant_override("shadow_offset_x", 2)
	_titre.add_theme_constant_override("shadow_offset_y", 2)
	_credit = _texte(8, "ciel_2")
	_credit.text = str(_reg["credit"])
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	for l in _reg["lignes"]:
		var accorde: bool = l["texte"] is Dictionary
		var son: String = l["id"] + ("_" + _genre if accorde else "")
		var d := float(durees[son])
		debuts[l["id"]] = t
		lignes.append({"id": l["id"], "texte": l["texte"][_genre] if accorde else l["texte"], "son": son, "debut": t, "fin": t + d})
		t += d + float(l["silence"])
	duree = t + float(_reg["fin"])
	for s in _reg["scenes"]:
		var debut := 0.0 if scenes.is_empty() else float(debuts[s["ligne"]]) + float(s.get("decalage", 0.0))
		if not scenes.is_empty():
			scenes[-1]["fin"] = debut
		scenes.append({"decl": s, "debut": debut, "fin": duree, "couches": []})
		for b in s.get("sons", []):
			for k in int(b.get("fois", 1)):
				_sons.append({"a": debut + float(b["a"]) + k * float(b.get("tous_les", 0.0)), "son": b["son"], "db": float(b.get("db", 0.0))})
	_sons.sort_custom(func(a, b): return a["a"] < b["a"])


func _creer_scene(s: Dictionary) -> void:
	var n := Node2D.new()
	n.visible = false
	_tableau.add_child(n)
	s["noeud"] = n
	for c in s["decl"]["couches"]:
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
	elif c.has("lueur"):
		n = Node2D.new()
		n.draw.connect(_dessiner_lueur.bind(n, c))
	else:
		n = Node2D.new()
		n.draw.connect(_dessiner_fumee.bind(n, c))
	if c.get("retourne", false) and "flip_h" in n:
		n.flip_h = true
	if c.has("tourne"):
		n.rotation_degrees = float(c["tourne"])
	parent.add_child(n)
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
		var ecart := (float(tirage % 1000) / 1000.0 - 0.5) * 2.0
		var teinte := Donnees.couleur(str(f["couleurs"][tirage % f["couleurs"].size()]))
		var fond: bool = f.get("fond", false)       # la bouffée fond en rapetissant, au lieu de pâlir
		teinte.a = float(f.get("force", 0.8)) * (1.0 if fond else (1.0 - age) * minf(1.0, age * 8.0))
		var p := Vector2(float(f["vers"][0]) * age + ecart * float(f["ecart"]) * (0.3 + age), float(f["vers"][1]) * age)
		var r := lerpf(float(f["rayon"][0]), float(f["rayon"][1]), age)
		if fond:
			r *= minf(1.0, minf(age * 6.0, (1.0 - age) * 2.5))
		n.draw_circle(p.round(), roundf(r), teinte)


# ------------------------------------------------------------------ mise en place
func placer(e: Vector2) -> void:
	size = e
	var reste := maxf(0.0, e.y - HAUTEUR - BANDE_HAUT - BANDE_BAS)
	var l := minf(e.x, LARGEUR_MAX)
	_tableau.size = Vector2(l, HAUTEUR)
	_tableau.position = Vector2((e.x - l) / 2, BANDE_HAUT + reste / 2).round()
	_voile.size = _tableau.size
	var bas := _tableau.position.y + HAUTEUR
	_titre.size = Vector2(e.x, 50)
	_titre.position = Vector2(0, _tableau.position.y + 58)
	_credit.size = Vector2(200, 12)
	_credit.position = Vector2(_tableau.position.x + 8, bas - 15)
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
	for id in _boucles:
		var j: AudioStreamPlayer = _boucles[id]
		var cible := db_to_linear(float(voulues[id])) if voulues.has(id) else 0.0
		j.volume_db = linear_to_db(maxf(0.001, move_toward(db_to_linear(j.volume_db), cible, get_process_delta_time() * 0.6)))


## Fin ou saut : la voix et les ambiances s'effacent avec l'image.
func _taire() -> void:
	for j in _boucles.values() + [_voix]:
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
		_voile.color.a = maxf(_voile.color.a, clampf(1.0 - reste / 0.6, 0.0, 1.0))
	var titre: Dictionary = s["decl"].get("titre", {})
	_titre.visible = not titre.is_empty()
	_credit.visible = _titre.visible
	if _titre.visible:
		_titre.modulate.a = clampf((t - float(titre["a"])) / 1.2, 0.0, 1.0)
		_credit.modulate.a = _titre.modulate.a * 0.8
	var l := _ligne_a(temps)
	_sous_titre.visible = l >= 0 and temps < lignes[l]["fin"] + 0.7
	if _sous_titre.visible:
		_sous_titre.text = lignes[l]["texte"].replace("...", "…")


func _poser_scene(s: Dictionary) -> void:
	var t: float = temps - s["debut"]
	var longueur: float = s["fin"] - s["debut"]
	s["noeud"].position.x = roundf(_tableau.size.x / 2)
	for couche in s["couches"]:
		var c: Dictionary = couche["decl"]
		var n: Node2D = couche["noeud"]
		var de := float(c.get("de", 0.0))
		var a := float(c.get("a", longueur + FONDU))
		var f := clampf((t - de) / (a - de), 0.0, 1.0)
		if c.has("elan"):        # départ lent, de plus en plus vite (la fusée)
			f = pow(f, float(c["elan"]))
		var p := Vector2(float(c.get("x", 0)), float(c.get("y", 0)))
		if c.has("vers"):
			p = p.lerp(Vector2(float(c["vers"][0]), float(c["vers"][1])), f)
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
		if n is AnimatedSprite2D and c.has("humain"):
			var anim: String = c["anim"] if t < a or not c.has("puis") else c["puis"]
			if n.animation != anim:
				n.play(anim)
			n.speed_scale = float(c.get("allure", 1.0))
		if c.has("lueur") or c.has("fumee"):
			n.queue_redraw()
