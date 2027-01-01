extends VBoxContainer
## Le tableau de l'ascenseur (data/carte/plans_interieurs.json « ascenseur » d'un étage) : un bouton par étage, le toit en
## haut, le rez-de-chaussée en bas ; celui où l'on est reste enfoncé, celui où l'on habite porte le lit.

var hud: Node


func construire(h: Node) -> void:
	hud = h
	var et: Node = hud.partie.interieurs.etages
	var rang: int = hud.partie.interieurs.rang_ici()
	add_theme_constant_override("separation", 6)
	hud._titre(self, Langue.t("Ascenseur"))
	var n: Array = et.niveaux(rang).duplicate()
	n.reverse()
	var liste := Defile.new()
	add_child(liste)
	var g := GridContainer.new()
	g.name = "Etages"
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 4)
	liste.add_child(g)
	var haut: float = hud.pour_agrandir(26)
	var chez: int = et.logement(rang)
	for r in n:
		var b := Button.new()
		b.name = "Etage%d" % et.etage(r)
		b.text = et.nom_d_etage(r)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(132, haut)
		b.disabled = r == rang
		if r == chez:
			b.icon = Donnees.texture(str(Donnees.interieurs["fenetre"]["chez_soi_icone"]))
			b.expand_icon = true
			b.tooltip_text = et.refus(et.bas(rang))
		b.pressed.connect(func():
			hud.fermer_panneau()
			et.ascenseur(r))
		g.add_child(b)
	var rangs := ceili(n.size() / 2.0)
	liste.custom_minimum_size = Vector2(2 * 132 + 6, minf(rangs * (haut + 4.0), hud.place_fenetre().y - 90.0))
	if chez >= 0 and chez != rang:
		hud._centrer(hud._ligne(self, et.refus(rang), "ciel_4", 270))
