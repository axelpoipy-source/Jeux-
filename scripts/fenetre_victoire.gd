class_name FenetreVictoire
extends FenetreCampagne
## Après une victoire (Axel, 26/12, idée 3) : ce que l'armée a pris, les armes ramassées, et la récompense qu'on
## choisit. Ouverte par scripts/fenetre_voisins.gd avec {"v", "page": "victoire"}. Règles : scripts/gloire.gd.


func montrer(boite: Control, cle: String) -> void:
	var g: Gloire = diplo.gloire
	var x := g.victoire_sur(cle)
	if x.is_empty():
		_aller.call_deferred(null)
		return
	var cible: Dictionary = diplo.voisin(cle)
	var p: Dictionary = x["pris"]
	var bas := _enseigne(boite, cible, Donnees.phrase(Gloire.mot("titre"), cible["nom"]), 60.0, 32.0)
	_image(bas, blason(cible), 28.0).position = Vector2(6, 2)
	var pris := _groupe(bas, LARGEUR - 50.0)
	pris.position = Vector2(42, 2)
	_prises(pris, p)
	if not p.get("armes", {}).is_empty():
		var l := _groupe(boite, LARGEUR)
		l.name = "Armes"
		for id in p["armes"]:
			_pose(l, Donnees.icone_ressource(id), 16.0, Donnees.nom_ressource(id))
			_petit(_mot(l, "× %d  " % int(p["armes"][id]))).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ecrire_ici(boite, Gloire.mot("question"), 12.0)
	var cartes := _groupe(boite, LARGEUR)
	for c in Gloire.conf()["choix"]:
		_recompense(cartes, c, cible, p, cle)
	_se_refaire(boite)


## Une récompense : son dessin sur le socle clair, son nom, ce qu'elle apporte.
func _recompense(cartes: Control, c: Dictionary, cible: Dictionary, p: Dictionary, cle: String) -> void:
	var g: Gloire = diplo.gloire
	var id := str(c["id"])
	var la: bool = p["choix"] == id
	var non: String = g.refus(cible, id) if not la else ""
	var b := Button.new()
	b.name = "Choix_" + id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2((LARGEUR - 12.0) / 3.0, 80)
	if la:
		b.add_theme_stylebox_override("normal", hud._theme.get_stylebox("pressed", "Button"))
	cartes.add_child(b)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	b.add_child(col)
	_pose(col, str(c["icone"]), 26.0, str(c["nom"])).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var aide := str(c["aide"])
	for t in [_mot(col, str(c["nom"])), _petit(_mot(col, Gloire.mot("choisi") if la else non if non != "" else aide % g.recrues(cible) if "%d" in aide else aide, "ciel_4" if la else "sable_3"))]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = b.custom_minimum_size.x - 12.0
	_laisser_passer(col)
	col.modulate.a = 1.0 if la or p["choix"] == "" and non == "" else 0.55
	b.pressed.connect(func():
		if p["choix"] != "":
			_dire(Gloire.mot("rapporte"))
		elif non != "":
			_dire(non)
		elif g.choisir(cle, id):
			Sons.interface("ouvrir"))
