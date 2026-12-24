extends VBoxContainer
## Fenêtre du râtelier (demande d'Axel du 24/12 : « y stocker des outils ») : les outils du sac à gauche,
## les crochets à droite. Toucher un outil le fait passer de l'autre côté ; pendu, il se voit sur le
## râtelier et ne pèse plus. Mots et tailles : data/carte/interieurs.json « fenetre.ratelier ».

var hud: Node
var ratelier: Node
var _vu := 0


func construire(h: Node, o: Node) -> void:
	hud = h
	ratelier = o
	_vu = _etat()
	var c: Dictionary = Donnees.interieurs["fenetre"]["ratelier"]
	add_theme_constant_override("separation", 4)
	hud._titre(self, str(c["titre"]))
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 14)
	corps.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(corps)
	var cote := float(c["case"])
	var a_moi := _colonne(corps, str(c["sac"]))
	var liste := Defile.new()
	a_moi.add_child(liste)
	var outils := _grille(liste, "Sac", int(c["colonnes_sac"]))
	for id in _outils_du_sac():
		_case(outils, id, Etat.quantite_libre(id), Etat.est_en_main(id), cote, hud.partie.interieurs.pendre)
	for i in maxi(0, int(c["colonnes_sac"]) * 2 - outils.get_child_count()):
		outils.add_child(hud._case_sac(null, 0, false, cote, Callable()))
	liste.montrer_grille(outils, cote, int(c["rangs_visibles"]))
	var la := _colonne(corps, "%s  %d / %d" % [c["pendus"], ratelier.outils_pendus(), ratelier.crochets()])
	var pendus := _grille(la, "Pendus", int(c["colonnes"]))
	for id in ratelier.contenu:
		for i in int(ratelier.contenu[id]):
			_case(pendus, id, 1, false, cote, hud.partie.interieurs.decrocher)
	for i in maxi(0, ratelier.crochets() - pendus.get_child_count()):
		pendus.add_child(hud._case_sac(null, 0, false, cote, Callable()))


func _outils_du_sac() -> Array:
	var ids: Array = Etat.inventaire.keys().filter(func(id): return Etat.est_outil(id) and Etat.quantite_libre(id) > 0)
	ids.sort_custom(hud._ordre_sac)
	return ids


func _colonne(parent: Control, titre: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	parent.add_child(v)
	hud._centrer(hud._ligne(v, titre, "ciel_4", 120))
	return v


func _grille(parent: Control, nom: String, colonnes: int) -> GridContainer:
	var g := GridContainer.new()
	g.name = nom
	g.columns = colonnes
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	parent.add_child(g)
	return g


func _case(grille: Control, id: String, n: int, en_main: bool, cote: float, geste: Callable) -> void:
	var b: Button = hud._case_sac(Donnees.dessin_ressource(id), n, en_main, cote, func():
		if is_instance_valid(ratelier) and not geste.call(ratelier, id):
			hud.secouer(self))
	b.tooltip_text = Donnees.nom_ressource(id)
	b.set_meta("ressource", id)
	grille.add_child(b)


func _etat() -> int:
	return hash([ratelier.contenu, Etat.inventaire, Etat.en_main()])


## Se refait dès que quelque chose a bougé, ici ou chez l'autre joueur.
func _process(_delta: float) -> void:
	if not is_instance_valid(ratelier):
		set_process(false)
		hud.fermer_panneau()
	elif _etat() != _vu:
		set_process(false)
		hud._remplir.call_deferred(ratelier)
