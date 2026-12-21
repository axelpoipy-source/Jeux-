class_name DerouleButin
extends Control
## Déroulé de ce qui vient d'entrer dans le sac (demande d'Axel, 21/12) : une icône et sa quantité
## glissent sous l'icône du sac, la plus récente en haut, puis s'effacent d'elles-mêmes.
## Reprendre la même ressource avant que sa ligne s'efface augmente son nombre au lieu d'en ajouter
## une. Aucun texte : le nom reste dans le sac. Réglages : data/inventaire.json « deroule ».

var _lignes: Array[Dictionary] = []   # {id, n, age, y, x, bond, noeud, nombre}, la plus récente en tête


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Etat.ressources_gagnees.connect(ajouter)


func _conf(cle: String, defaut: float) -> float:
	return float(Donnees.inventaire.get("deroule", {}).get(cle, defaut))


func ajouter(gain: Dictionary) -> void:
	for id in gain:
		var n := int(gain[id])
		if n <= 0:
			continue
		var l := _ligne_de(id)
		if l.is_empty():
			l = _creer(id)
			_lignes.push_front(l)
		l["n"] += n
		l["age"] = 0.0
		l["bond"] = 1.0
		(l["nombre"] as Label).text = "+%d" % l["n"]
		(l["noeud"] as Control).reset_size()
	while _lignes.size() > maxi(1, int(_conf("lignes_max", 6))):
		_lignes.pop_back()["noeud"].queue_free()


func vider() -> void:
	for l in _lignes:
		l["noeud"].queue_free()
	_lignes.clear()


## Ce qui est montré en ce moment : ressource -> quantité.
func montre() -> Dictionary:
	var r := {}
	for l in _lignes:
		r[l["id"]] = l["n"]
	return r


func _ligne_de(id: String) -> Dictionary:
	for l in _lignes:
		if l["id"] == id:
			return l
	return {}


func _creer(id: String) -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cartouche := StyleBoxTexture.new()
	cartouche.texture = Donnees.texture("ui/barre/etiquette.png")
	cartouche.set_texture_margin_all(4)
	for cote in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		cartouche.set_content_margin(cote, 4.0 if cote in [SIDE_LEFT, SIDE_RIGHT] else 1.0)
	p.add_theme_stylebox_override("panel", cartouche)
	var paire := HBoxContainer.new()
	paire.add_theme_constant_override("separation", 3)
	paire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(paire)
	var chemin := Donnees.icone_ressource(id)
	if chemin != "":
		var ic := TextureRect.new()
		ic.texture = Donnees.texture(chemin)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(10, 10)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paire.add_child(ic)
	else:
		# une ressource sans dessin garde son nom, sinon la ligne ne dirait rien
		paire.add_child(_mot(Donnees.nom_ressource(id)))
	var nombre := _mot("")
	paire.add_child(nombre)
	p.modulate.a = 0.0
	add_child(p)
	return {"id": id, "n": 0, "age": 0.0, "y": 0.0, "x": _conf("glisse", 14), "bond": 0.0, "noeud": p, "nombre": nombre}


func _mot(texte: String) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Appelé par le HUD à chaque image. coin : coin haut droit du déroulé, en unités d'interface.
## Une fenêtre ouverte le cache et arrête son temps : on voit ses gains en la refermant.
func suivre(delta: float, coin: Vector2, cache: bool) -> void:
	visible = not cache
	if cache:
		return
	position = coin
	var duree := _conf("duree_s", 2.5)
	var fondu := maxf(0.01, _conf("fondu_s", 0.6))
	var vite := minf(1.0, delta * 14.0)
	var y := 0.0
	for l in _lignes.duplicate():
		l["age"] += delta
		var p: Control = l["noeud"]
		if l["age"] >= duree + fondu:
			_lignes.erase(l)
			p.queue_free()
			continue
		l["x"] = lerpf(l["x"], 0.0, vite)
		l["y"] = lerpf(l["y"], y, vite)
		l["bond"] = maxf(0.0, l["bond"] - delta * 4.0)
		p.position = Vector2(l["x"] - p.size.x, l["y"]).round()
		var a := clampf((duree + fondu - l["age"]) / fondu, 0.0, 1.0)
		var eclat: float = 1.0 + 0.35 * l["bond"]
		p.modulate = Color(eclat, eclat, eclat, minf(a, move_toward(p.modulate.a, 1.0, delta * 8.0)))
		y += p.size.y + _conf("ecart", 1)
