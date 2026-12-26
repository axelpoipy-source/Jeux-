extends Button
## Le danger en cours dans la cité, en un petit cartouche sous les icônes du haut : son signe, son nom et où
## il en est. Le toucher ouvre la fenêtre des dangers (scripts/fenetre_perils.gd). Rien sans danger.

var hud: CanvasLayer = null
var _signe: TextureRect = null
var _nom: Label = null
var _compte: Label = null
var _temps := 0.0
var _attente := 0.0
var _rangee: HBoxContainer = null


func configurer(h: CanvasLayer) -> void:
	hud = h
	visible = false
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func(): _toucher())
	_rangee = HBoxContainer.new()
	_rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rangee.add_theme_constant_override("separation", 4)
	_rangee.position = Vector2(5, 3)
	add_child(_rangee)
	_signe = TextureRect.new()
	_signe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_signe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_signe.custom_minimum_size = Vector2(20, 20)
	_signe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rangee.add_child(_signe)
	var mots := VBoxContainer.new()
	mots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mots.add_theme_constant_override("separation", -3)
	_rangee.add_child(mots)
	_nom = Label.new()
	_nom.add_theme_font_size_override("font_size", 9)
	_nom.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	mots.add_child(_nom)
	_compte = Label.new()
	_compte.add_theme_font_size_override("font_size", 8)
	_compte.add_theme_color_override("font_color", Donnees.couleur("sable_3"))
	mots.add_child(_compte)
	var cadre: StyleBox = hud._etiquette.get_theme_stylebox("panel")
	for e in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(e, cadre)


func _perils() -> Node:
	if hud.partie == null or hud.partie.monde == null or hud.partie.monde.get("cite") == null or not hud.partie.monde.cite.existe():
		return null
	return hud.partie.monde.cite.perils


func _toucher() -> void:
	var d: Node = _perils().cite.diplomatie
	if _espion() == "pris":
		hud._ouvrir("voisins", {"v": d.guerre.espions.prisonnier()["v"], "page": "prisonnier"})
		return
	if _espion() == "rode":
		if hud.partie.vue_haute:
			d.guerre.espions.aller_voir()
		else:
			hud._ouvrir("voisins", {"page": "guet"})
		return
	if d.troupe.bataille.au_contact() or _perils().actif().is_empty() and (d.guerre.theatre.possible() or not d.guerre.theatre.scene().is_empty()):
		hud.commandement.ouvrir()
	elif _bataille() or _perils().actif().is_empty() and d.guerre.siege().is_empty():
		hud.basculer("bataille")
	elif _perils().actif().is_empty():
		hud._ouvrir("voisins", {"v": d.guerre.siege()["v"], "page": "siege"})
	else:
		hud.basculer("perils")


## Une bataille loin d'ici, qu'on dirige depuis sa fenêtre.
func _bataille() -> bool:
	return _perils().cite.diplomatie.batailles().size() > 0


## Un espion en ville ("rode") ou au cachot ("pris"), quand rien de plus pressant n'arrive ; sinon "".
func _espion() -> String:
	var p := _perils()
	if p == null or not p.actif().is_empty() or _bataille() or not p.cite.diplomatie.guerre.siege().is_empty():
		return ""
	var e: Espions = p.cite.diplomatie.guerre.espions
	return "pris" if not e.prisonnier().is_empty() else "rode" if e.intrus().get("dit", false) else ""


func _process(delta: float) -> void:
	var p := _perils()
	var montre: bool = p != null and not (hud.commandement.actif and hud.commandement.visible) and (not p.actif().is_empty() or not p.cite.diplomatie.batailles().is_empty() or not p.cite.diplomatie.guerre.siege().is_empty() or _espion() != "") and hud._panneau == null and not hud._bandeau_lu()
	if montre != visible:
		visible = montre
		_attente = 0.0
	if not montre:
		return
	_temps += delta
	_signe.modulate = Color.WHITE.lerp(Donnees.couleur("fruit_2"), 0.25 + 0.25 * sin(_temps * 4.0))
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = 0.5
	var ici := _espion()
	if ici != "":
		var te: Dictionary = Espions.conf()["textes"]
		_signe.texture = Donnees.texture("ui/campagne/contre_espion.png")
		_nom.text = str(te["court_" + ici])
		_compte.text = str(te["court_%s_2" % ici])
	elif p.actif().is_empty():                 # notre armée, devant chez l'ennemi
		var devant: Dictionary = p.cite.diplomatie.guerre.siege()
		var q: Dictionary = p.cite.diplomatie.batailles()[0] if devant.is_empty() else {}
		var t: Dictionary = (Bataille if devant.is_empty() else Campagne).conf()["textes"]
		_signe.texture = Donnees.texture("ui/voisins/attaque.png" if devant.is_empty() else "ui/campagne/siege.png")
		if not devant.is_empty():
			var s: Dictionary = devant["siege"]
			_nom.text = str(t["titre_siege"]) % p.cite.diplomatie.voisin(devant["v"])["nom"]
			_compte.text = str(t["court_attend"]) % ceili(float(s["attente"])) if s["ordre"] == "" else str(t["court_petite" if Theatre.petite(devant) else "court_siege"])
		else:
			_nom.text = str(t["titre"])
			_compte.text = str(t["court_avant"]) % ceili(q["avant"]) if float(q["avant"]) > 0.0 else str(t["court"])
	else:
		_signe.texture = Donnees.texture(str(p.decl(p.actif()["id"])["icone"]))
		_nom.text = p.nom()
		_compte.text = p.compte()
	_rangee.reset_size()
	size = _rangee.size + Vector2(10, 6)
	custom_minimum_size = size
	var place: Rect2 = hud.place_en_haut()
	position = Vector2(hud._taille_ecran().x - size.x - 4.0, place.end.y + 3.0).round()
	var tete: Control = hud.vue_cite._tete          # le compte de la cité, vue d'en haut
	if tete.is_visible_in_tree() and Rect2(position, size).intersects(tete.get_rect().grow(2.0)):
		position.y = roundf(tete.position.y + tete.size.y + 3.0)
