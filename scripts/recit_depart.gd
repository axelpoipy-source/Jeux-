extends Control
## Le but du jeu raconté en images pendant que le monde se construit (demande d'Axel, 22/12) : seul au
## début, le personnage rencontre d'autres humains, bâtit un camp, voit naître des enfants, puis la
## nuit tombe sur la tribu et ses étoiles à atteindre. Tout est décrit dans data/apparence.json
## (« chargement ») ; la scène entière se déduit de part (0 à 1), sans état caché.

const TAILLE := 2.0             # agrandissement des personnages et du camp
const MEDAILLON := 24.0
# couches du paysage : images qui se suivent, part du défilement
const CIEL := [["backgrounds/ciel_aube.png"], 0.25]
const PLAINE := [["backgrounds/loin_pl_plaine_a.png", "backgrounds/loin_pl_plaine_b.png"], 1.0]

var hud: CanvasLayer            # pour son thème et ses cadres ornés
var personne: Dictionary = {}
var voulu := 0.0                # part du chargement permise par la construction du monde
var part := 0.0                 # part racontée

var _reg: Dictionary
var _duree := 15.0
var _nuit := 0.0
var _ciel: Control
var _plaine: Control
var _etoiles: Control
var _scene: Node2D
var _heros: AnimatedSprite2D
var _gens: Array = []           # {"decl", "sprite"}
var _camp: Array = []           # {"decl", "sprite"}
var _feu: Node2D
var _lueur: Node2D
var _panneau: PanelContainer
var _frise: Control
var _phrase: Label
var _passer: Button
var _bustes: Array = []
var _acte := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reg = Donnees.apparence["chargement"]
	_duree = float(_reg["duree_min_s"])
	_ciel = _toile(func(): _dessiner_couche(_ciel, CIEL, _defile(part)))
	_etoiles = _toile(func(): _carreler(_etoiles, ["backgrounds/etoiles.png"], 0.0, 0.0))
	_plaine = _toile(func(): _dessiner_couche(_plaine, PLAINE, _defile(part)))
	_lueur = Node2D.new()
	_lueur.draw.connect(func():
		for k in 4:
			var c := Donnees.couleur("feu_2")
			c.a = 0.07 * (0.35 + _nuit)
			_lueur.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
			_lueur.draw_circle(Vector2.ZERO, 45.0 + 32.0 * k, c))
	add_child(_lueur)
	_scene = Node2D.new()
	_scene.y_sort_enabled = true
	add_child(_scene)
	for d in _reg["camp"]:
		var sp := Sprite2D.new()
		sp.texture = Donnees.texture(d["image"])
		sp.centered = false
		sp.region_enabled = true
		sp.scale = Vector2(TAILLE, TAILLE)
		_scene.add_child(sp)
		_camp.append({"decl": d, "sprite": sp})
	_creer_feu()
	for d in _reg["gens"]:
		var sp: AnimatedSprite2D
		if d.get("enfant", false):
			sp = FabriqueSprites.creer(Donnees.population["variante_enfant"]["tenues"][""])
		else:
			sp = FabriqueSprites.creer(Donnees.population["variantes"][int(d["variante"])]["tenues"][""])
			sp.material = Apparence.materiau(int(d["variante"]), d.get("traits", {}))
		_poser(sp)
		_gens.append({"decl": d, "sprite": sp})
	_heros = Apparence.sprite(personne)
	_poser(_heros)
	_creer_panneau()
	_passer = Button.new()
	_passer.name = "Passer"
	_passer.icon = Donnees.texture("ui/icone_vitesse.png")
	_passer.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_passer.tooltip_text = str(_reg["passer"])
	_passer.focus_mode = Control.FOCUS_NONE
	_passer.custom_minimum_size = Vector2(36, 28)
	_passer.visible = false
	_passer.pressed.connect(passer)
	add_child(_passer)
	_passer.reset_size()


func _toile(dessin: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(dessin)
	add_child(c)
	return c


func _poser(sp: AnimatedSprite2D) -> void:
	sp.scale = Vector2(TAILLE, TAILLE)
	var ombre := Node2D.new()
	ombre.show_behind_parent = true
	ombre.draw.connect(func():
		var c := Donnees.couleur("nuit_1")
		c.a = 0.4
		ombre.draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.28))
		ombre.draw_circle(Vector2.ZERO, 10.0, c))
	sp.add_child(ombre)
	_scene.add_child(sp)


func _creer_feu() -> void:
	var f: Dictionary = _reg["feu"]
	_feu = Node2D.new()
	_scene.add_child(_feu)
	var t: Dictionary = Donnees.flammes["types"][f["flammes"]]
	var flammes := FabriqueSprites.creer({"feuille": t["feuille"], "cadre": t["cadre"],
		"animations": {"feu": {"ligne": 0, "frames": t["frames"], "fps": t["fps"]}}})
	flammes.position = Vector2(0, float(f["flammes_y"]))
	for n in [_image_au_pied(f["fond"]), flammes, _image_au_pied(f["devant"])]:
		_feu.add_child(n)
	_feu.scale = Vector2(TAILLE, TAILLE)


func _image_au_pied(chemin: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = Donnees.texture(chemin)
	sp.centered = false
	var t := sp.texture.get_size()
	sp.offset = Vector2(-t.x / 2, -t.y)
	return sp


## Le cadre orné du haut : les médaillons des actes sur leur cordelette, et la phrase de l'acte.
func _creer_panneau() -> void:
	_panneau = PanelContainer.new()
	_panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panneau)
	var p := _panneau
	p.resized.connect(func(): hud._cuire_panneau(p))
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 2)
	_panneau.add_child(boite)
	_frise = Control.new()
	_frise.custom_minimum_size = Vector2(320, MEDAILLON)
	_frise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frise.draw.connect(_dessiner_frise)
	boite.add_child(_frise)
	_phrase = Label.new()
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase.add_theme_font_size_override("font_size", 12)
	_phrase.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	boite.add_child(_phrase)
	for a in _reg["actes"]:
		_bustes.append(_medaillon(a))


## L'image au creux d'un médaillon : le visage d'un humain, ou une icône.
func _medaillon(a: Dictionary) -> TextureRect:
	var im := TextureRect.new()
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	im.size = Vector2(MEDAILLON, MEDAILLON)
	if a.has("buste"):
		var decl: Dictionary
		if a["buste"] is String and a["buste"] == "enfant":
			decl = Donnees.population["variante_enfant"]
		elif a["buste"] is String:
			var v := int(Apparence.silhouette(personne["silhouette"])["variante"])
			decl = Donnees.population["variantes"][v]
			im.material = Apparence.materiau(v, personne)
		else:
			decl = Donnees.population["variantes"][int(a["buste"])]
		var at := AtlasTexture.new()
		at.atlas = Donnees.texture(decl["tenues"][""]["directions"]["face"]["feuille"])
		at.region = _visage(at.atlas)
		im.texture = at
	else:
		im.texture = Donnees.texture(a["icone"])
	_frise.add_child(im)
	return im


## La tête, cherchée en haut de la première image (adulte ou enfant n'ont pas la même taille).
func _visage(t: Texture2D) -> Rect2:
	var img := t.get_image()
	var k := img.get_width() / t.get_width()
	var cadre := img.get_region(Rect2i(0, 0, 40 * k, 40 * k)).get_used_rect()
	return Rect2(20 - 7, floorf(float(cadre.position.y) / k), 14, 13)


# ------------------------------------------------------------------ mise en place
func placer(e: Vector2) -> void:
	size = e
	for c in [_ciel, _etoiles, _plaine]:
		c.size = e
		c.queue_redraw()
	_panneau.reset_size()
	_panneau.position = Vector2((e.x - _panneau.size.x) / 2, 5).round()
	_passer.position = (e - _passer.size - Vector2(10, 8)).round()
	_montrer()


## La plaine à l'aube, immobile : le fond de l'écran de création.
static func dessiner_plaine(toile: Control) -> void:
	for couche in [CIEL, PLAINE]:
		_dessiner_couche(toile, couche, 0.0)


## Une couche du paysage, posée en bas ; decalage : ce que le marcheur a déjà parcouru.
static func _dessiner_couche(toile: Control, couche: Array, decalage: float) -> void:
	if couche == CIEL:
		toile.draw_rect(Rect2(Vector2.ZERO, toile.size), Donnees.couleur("ciel_1"))
	var h := Donnees.texture(couche[0][0]).get_size().y
	_carreler(toile, couche[0], decalage * float(couche[1]), toile.size.y - h)


static func _carreler(toile: Control, images: Array, decalage: float, y: float) -> void:
	var l := Donnees.texture(images[0]).get_size().x
	var k := int(decalage / l)
	var x := -roundf((decalage - k * l) * 2.0) / 2.0
	while x < toile.size.x:
		toile.draw_texture(Donnees.texture(images[k % images.size()]), Vector2(x, y))
		x += l
		k += 1


# ------------------------------------------------------------------ récit
func monde_pret() -> void:
	voulu = 1.0
	_passer.visible = true


func passer() -> void:
	if voulu >= 1.0:
		part = 1.0


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		passer()


func _process(delta: float) -> void:
	if part >= 1.0:
		return
	# une image longue (le monde se construit) ne fait pas sauter le récit
	part = move_toward(part, voulu, minf(delta, 0.1) / _duree)
	_montrer()


func _defile(p: float) -> float:
	return minf(p, float(_reg["marche_jusqu_a"])) * _duree * float(_reg["vitesse_px"])


## Avancement (0 à 1) d'une chose qui dure de d["de"] à d["a"].
func _entre(d: Dictionary) -> float:
	return clampf((part - float(d["de"])) / (float(d["a"]) - float(d["de"])), 0.0, 1.0)


## Pose toute la scène à l'instant part.
func _montrer() -> void:
	var marche: bool = part < float(_reg["marche_jusqu_a"])
	var c := Vector2(roundf(size.x / 2), size.y - 34.0)      # centre du camp, sur l'herbe
	if marche:
		_ciel.queue_redraw()
		_plaine.queue_redraw()
	var i := -1
	for a in _reg["actes"]:
		if part >= float(a["a"]):
			i += 1
	if i != _acte:
		_acte = i
		_phrase.text = str(_reg["actes"][i]["texte"])
	_frise.queue_redraw()

	_nuit = _entre(_reg["nuit"])
	_plaine.modulate = Color.WHITE.lerp(Color(str(_reg["nuit"]["teinte"])), _nuit)
	_ciel.modulate = _plaine.modulate
	_etoiles.modulate.a = _nuit
	var teinte := Color.WHITE.lerp(Color(str(_reg["nuit"]["gens"])), _nuit)

	_heros.position = c + Vector2(float(_reg["place"]), 0)
	_heros.modulate = teinte
	_animer(_heros, "marche" if marche else "idle_face", 0.7)
	for g in _gens:
		_montrer_humain(g["decl"], g["sprite"], c, marche, teinte)
	for b in _camp:
		var d: Dictionary = b["decl"]
		var sp: Sprite2D = b["sprite"]
		var t := sp.texture.get_size()
		var h := ceilf(t.y * _entre(d))
		sp.visible = h > 0.0
		sp.region_rect = Rect2(0, t.y - h, t.x, h)
		sp.offset = Vector2(-t.x / 2, -h)
		sp.position = c + Vector2(float(d["x"]), float(d["y"]))
		sp.modulate = teinte
	var f: Dictionary = _reg["feu"]
	_feu.visible = part >= float(f["allume"])
	_feu.position = c + Vector2(float(f["x"]), float(f["y"]))
	_lueur.visible = _feu.visible
	_lueur.position = _feu.position
	_lueur.queue_redraw()


## Un humain du récit : il arrive (de loin, ou d'une hutte), suit le marcheur, travaille, puis se
## tourne vers le feu.
func _montrer_humain(d: Dictionary, sp: AnimatedSprite2D, c: Vector2, marche: bool, teinte: Color) -> void:
	var reste := maxf(0.0, float(d["arrive"]) - part) * _duree
	var cote := float(d["vient"])
	var place := float(d["place"])
	sp.position = c + Vector2(place + cote * reste * float(d["vitesse_px"]), float(d.get("y", 0)))
	var vu := float(d.get("apparait", -1.0))
	sp.modulate = teinte
	sp.modulate.a = clampf((part - vu) * _duree / 0.4, 0.0, 1.0) if vu >= 0.0 else 1.0
	var g: Dictionary = d.get("geste", {})
	if reste > 0.0:
		sp.flip_h = cote > 0.0
		_animer(sp, "marche", 0.9)
	elif marche:
		sp.flip_h = false
		_animer(sp, "marche", 0.7)
	elif not g.is_empty() and part >= float(g["de"]) and part < float(g["a"]):
		sp.flip_h = g.get("gauche", false)
		_animer(sp, g["anim"], 1.0)
	else:
		sp.flip_h = place > 0.0
		_animer(sp, "idle", 1.0)


func _animer(sp: AnimatedSprite2D, anim: String, allure: float) -> void:
	sp.speed_scale = allure
	if sp.animation != anim:
		sp.play(anim)


## La cordelette du récit, et ses médaillons d'os qui s'éclairent l'un après l'autre.
func _dessiner_frise() -> void:
	var actes: Array = _reg["actes"]
	var pas := (_frise.size.x - MEDAILLON) / (actes.size() - 1)
	var y := MEDAILLON / 2
	# avancement le long de la corde : chaque acte mène de son médaillon au suivant
	var fin := 1.0 if _acte + 1 >= actes.size() else float(actes[_acte + 1]["a"])
	var debut := float(actes[_acte]["a"])
	var fait := (_acte + (part - debut) / (fin - debut)) * pas
	var x := 0.0
	while x < pas * (actes.size() - 1):
		var oui := x <= fait
		_frise.draw_rect(Rect2(y + x, y - 1, 3, 2), Donnees.couleur("sable_3" if oui else "terre_1"))
		_frise.draw_rect(Rect2(y + x + 2, y - 1, 1, 2), Donnees.couleur("sable_1" if oui else "nuit_2"))
		x += 3.0
	for i in actes.size():
		var eclat := 1.0 if i <= _acte else 0.4
		var centre := Vector2(roundf(i * pas) + y, y)
		_frise.draw_circle(centre, 9.0, Donnees.couleur("terre_1" if i <= _acte else "nuit_1"))
		_frise.draw_texture(Donnees.texture("ui/arbre_medaillon.png"), centre - Vector2(y, y), Color(eclat, eclat, eclat))
		_bustes[i].position = centre - Vector2(y, y)
		_bustes[i].modulate = Color(1, 1, 1, 1.0 if i <= _acte else 0.0)
