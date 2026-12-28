extends VBoxContainer
## Fenêtre d'une zone de stockage du camp (demande d'Axel du 21/12) : le sac à gauche, la réserve
## commune à droite, chacun avec sa jauge de poids. Toucher une chose la fait passer de l'autre côté
## (une à la fois ; toute la pile avec Ctrl ou un appui long, comme sur la peau de l'atelier) ; le
## bouton du milieu vide le sac d'un coup, sauf les outils et les vêtements.

var hud: Node
var zone: Node


func construire(h: Node, z: Node) -> void:
	hud = h
	zone = z
	add_theme_constant_override("separation", 4)
	var nom := str(z.def.get("nom", Langue.t("Réserve")))
	hud._titre(self, nom.left(1).to_upper() + nom.substr(1))
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 8)
	corps.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(corps)
	_cote(corps, "ui/icone_sac.png", Langue.t("Ton sac"), Etat.inventaire, Etat.capacite_sac(), "colonnes_sac", _ranger)
	var milieu := VBoxContainer.new()
	milieu.alignment = BoxContainer.ALIGNMENT_CENTER
	corps.add_child(milieu)
	var b := Button.new()
	b.name = "Vider"
	b.icon = Donnees.texture("ui/reserve_vider.png")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 30)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = Langue.t("Vider son sac (sauf outils et vêtements)")
	b.pressed.connect(func():
		if not hud.vider_le_sac():
			hud.secouer(b)
		else:
			Sons.interface("ouvrir")
			_refaire())
	milieu.add_child(b)
	_cote(corps, "ui/reserve_ouvrir.png", Langue.t("La réserve du camp"), Etat.reserve, Etat.capacite_reserve, "colonnes", _prendre)


func _cote(parent: Control, icone: String, nom: String, contenu: Dictionary, limite: float, cle: String, action: Callable) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	parent.add_child(v)
	v.add_child(JaugePoids.creer(icone, Etat.poids_de(contenu), limite, nom, hud._encre("ciel_4"), 52.0))
	var conf: Dictionary = Donnees.inventaire.get("reserve", {})
	var colonnes := int(hud.pour_le_doigt(conf, cle, 6))
	var cote: float = hud.pour_le_doigt(conf, "case", 20)
	var liste := Defile.new()
	v.add_child(liste)
	var grille: GridContainer = hud.grille_inventaire(liste, func(id): _toucher(action, id),
		func(id): return Etat.quantite_libre(id) if is_same(contenu, Etat.inventaire) else int(contenu.get(id, 0)), colonnes, contenu, cote)
	liste.montrer_grille(grille, cote, int(hud.pour_le_doigt(conf, "rangs_visibles", 8)))
	# la fenêtre se refait à chaque geste : la liste reste où on l'avait laissée
	liste.suivre(hud._reserve_defile.get(cle, 0), func(y): hud._reserve_defile[cle] = y)
	for c in grille.get_children():
		if c.has_meta("ressource"):
			var id: String = c.get_meta("ressource")
			hud.appui_long(c, func(): action.call(id, int(contenu.get(id, 0)), c))
			c.set_meta("cote", nom)


func _toucher(action: Callable, id: String) -> void:
	action.call(id, 1 << 30 if hud.pile_demandee() else 1, null)


func _ranger(id: String, n: int, _c) -> void:
	# ce qu'on porte sur soi s'enlève d'abord dans le sac
	_apres(Etat.deposer(id, mini(n, Etat.quantite_libre(id))), "reserve_pleine")


func _prendre(id: String, n: int, _c) -> void:
	_apres(Etat.reprendre(id, n), "sac_plein")


func _apres(k: int, refus: String) -> void:
	if k <= 0:
		Etat.refuser_pour(refus)
		hud.secouer(self)
		return
	_refaire()


func _refaire() -> void:
	if zone and is_instance_valid(zone) and hud.partie.camp:
		hud.partie.camp.maj_reserve()
	hud._remplir.call_deferred(zone)
