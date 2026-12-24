class_name FenetrePerils
extends RefCounted
## Fenêtre du danger en cours dans la cité (data/perils.json) : ce qui se passe, ce qui protège déjà, et ce
## qu'on peut ordonner. Ouverte par hud._remplir ; la logique est dans scripts/perils.gd.

const LARGEUR := 300.0

var hud: CanvasLayer
var perils: Node
var v: Dictionary


func _init(h: CanvasLayer) -> void:
	hud = h
	perils = h.partie.monde.cite.perils
	v = Donnees.perils["voir"]


func remplir(boite: Control) -> void:
	var a: Dictionary = perils.actif()
	if a.is_empty():
		hud.fermer_panneau.call_deferred()
		return
	var p: Dictionary = perils.decl(a["id"])
	boite.add_theme_constant_override("separation", 5)
	hud._titre(boite, perils.nom())
	var l := _rangee(boite)
	_image(l, str(p["icone"]), 40.0)
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_child(mots)
	var compte: Label = hud._ligne(mots, perils.compte(), "ciel_4", LARGEUR - 52.0)
	_petit(hud._ligne(mots, str(p["aide"]), "ciel_3", LARGEUR - 52.0))
	var bas := _ce_qui_joue(a)
	if bas != "":
		_petit(hud._ligne(boite, bas, "sable_3", LARGEUR))
	for g in perils.gestes():
		_geste(boite, g)
	if a["id"] in ["crue", "incendie", "attaque"]:
		var pied := HBoxContainer.new()
		pied.alignment = BoxContainer.ALIGNMENT_CENTER
		boite.add_child(pied)
		var b: Button = hud._bouton(pied, str(v["y_aller"]), y_aller)
		b.custom_minimum_size = Vector2(90, 24)
		b.focus_mode = Control.FOCUS_NONE
	# le compte vit pendant qu'on lit ; quand le danger change d'état, la fenêtre se refait
	var horloge := Timer.new()
	horloge.wait_time = 0.5
	horloge.autostart = true
	boite.add_child(horloge)
	var etat := _etat_des_gestes()
	horloge.timeout.connect(func():
		if perils.actif().is_empty():
			hud.fermer_panneau()
		elif _etat_des_gestes() != etat:
			hud._remplir(null)
		else:
			compte.text = perils.compte())


func _etat_des_gestes() -> Array:
	return perils.gestes().map(func(g): return [g["fait"], g["suite"], perils.manque_pour(g)])


func _rangee(boite: Control) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 8)
	l.custom_minimum_size.x = LARGEUR
	boite.add_child(l)
	return l


func _image(boite: Control, chemin: String, cote: float) -> void:
	var ic := TextureRect.new()
	ic.texture = Donnees.texture(chemin)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(cote, cote)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boite.add_child(ic)


func _petit(l: Label) -> void:
	l.add_theme_font_size_override("font_size", 8)


## Ce qui aide déjà la cité ou aggrave le danger, en une phrase.
func _ce_qui_joue(a: Dictionary) -> String:
	match str(a["id"]):
		"incendie":
			if a["feux"].is_empty():
				return ""
			return str(v["eau_loin" if a["feux"].any(func(f): return f["eau"] == "loin") else "eau_proche"])
		"maladie":
			var noms: Array = perils.protections().map(func(x): return str(x["nom"]))
			var res: String = str(v["protege"]) + ", ".join(noms) + "." if not noms.is_empty() else str(v["rien_ne_protege"])
			for x in perils.aggravations():
				res += " " + str(v["aggrave_" + x])
			return res
		"attaque":
			var d: Node = perils.cite.diplomatie
			if a["issue"] != "":
				return ""
			var r: float = d.rapport_de_defense(a)
			return str(v["attaque_forces"]) % [int(a["n"]), d.defenseurs(a)] + " " + str(v["attaque_forte" if r > 1.12 else "attaque_egale" if r > 0.88 else "attaque_faible"])
	return ""


func _geste(boite: Control, g: Dictionary) -> void:
	var l := _rangee(boite)
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("separation", 0)
	l.add_child(mots)
	hud._ligne(mots, str(g["nom"]), "ciel_4", LARGEUR - 84.0)
	_petit(hud._ligne(mots, str(g["suite"]) if g["suite"] != "" else str(g["aide"]), "ciel_3", LARGEUR - 84.0))
	var manque: Array = perils.manque_pour(g)
	if not g["cout"].is_empty():
		hud._rangee_ressources(mots, g["cout"], "ciel_4", true)
	if not manque.is_empty():
		_petit(hud._ligne(mots, str(v["manque"]) % ", ".join(manque.map(func(id): return "%s (%d)" % [Donnees.nom_ressource(id), perils.a_de_quoi(id)])), "fruit_2", LARGEUR - 84.0))
	var texte: String = str(v["arreter"]) if g["fait"] and g["arrete"] else str(v["fait"]) if g["fait"] else str(v["ordonner"])
	var b: Button = hud._bouton(l, texte, func():
		if perils.ordonner(g["id"]):
			Sons.interface("ouvrir")
			hud._remplir(null), manque.is_empty() and (not g["fait"] or g["arrete"]))
	b.custom_minimum_size = Vector2(70, 28)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE


## La vue d'en haut, posée sur le danger.
func y_aller() -> void:
	var p: Vector2 = perils.lieu()
	hud.fermer_panneau()
	hud.partie.ouvrir_vue_haute()
	if hud.partie.vue_haute:
		hud.partie.deplacer_regard(p - hud.partie.monde.regard, true)
