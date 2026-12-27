class_name FenetreTerres
extends FenetreVoisins
## La fenêtre des terres (idée 8, Axel, 26/12) : la liste de celles qu'on peut tenir, puis pour chacune ce qu'elle
## donne, qui la garde, et ce qu'on peut y faire. Ouverte par scripts/fenetre_voisins.gd avec {"page": "terres"} ou
## {"page": "terres", "terre": clé}. Règles : scripts/territoires.gd, data/territoires.json.

var terres: Territoires
var t: Dictionary


func _init(h: CanvasLayer) -> void:
	super(h)
	terres = diplo.terres
	t = Territoires.conf()["textes"]


func montrer(boite: Control, cle: String, arg: Dictionary) -> void:
	if terres.terre(cle).is_empty():
		_toutes(boite)
	else:
		_une(boite, cle, arg)
	_se_refaire(boite)


## À qui elle est, en quelques mots.
func _a_qui(x: Dictionary) -> String:
	if x["a"] in ["", "nous"]:
		return str(t["libre" if x["a"] == "" else "nous"])
	var v_: Dictionary = diplo.voisin(x["a"])
	return Donnees.phrase(str(t["sujets" if v_["vassal"] else "eux"]), str(v_["nom"]))


func _toutes(boite: Control) -> void:
	hud._titre(boite, str(t["titre"]))
	var liste_: Array = terres.terres().keys()
	var miennes := terres.de("nous").size()
	if not terres.ouvertes() or liste_.is_empty():
		var non: String = str(t["aucune"]) if terres.ouvertes() else str(t["sans_savoir"]) % str(Donnees.technologies_par_id[Territoires.conf()["technologie"]]["nom"])
		hud._ligne(boite, non, "ciel_3", LARGEUR)
	else:
		var bilan := _petit(hud._ligne(boite, str(t["bilan"]) % [miennes, liste_.size() - miennes - terres.de("").size()], "sable_3", LARGEUR))
		bilan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var c: Vector2 = diplo.cite.centre()
		var menacee := str(terres.litige().get("terre", ""))
		liste_.sort_custom(func(a, b):
			if menacee in [a, b]:
				return a == menacee
			return Territoires.lieu(terres.terre(a)).distance_to(c) < Territoires.lieu(terres.terre(b)).distance_to(c))
		var defile := Defile.new()
		defile.name = "ListeTerres"
		var liste := VBoxContainer.new()
		liste.add_theme_constant_override("separation", 3)
		defile.add_child(liste)
		boite.add_child(defile)
		for cle in liste_:
			_rang(liste, cle)
		defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(liste_.size() * 41.0, hud.place_fenetre().y - 118.0))
	var pied := HBoxContainer.new()
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	boite.add_child(pied)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller(null))


func _rang(liste: Control, cle: String) -> void:
	var x := terres.terre(cle)
	var s := Territoires.sorte(x)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LARGEUR, 38)
	b.set_meta("terre", cle)
	b.pressed.connect(func(): _aller({"page": "terres", "terre": cle}))
	liste.add_child(b)
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 7
	l.offset_right = -8
	l.add_theme_constant_override("separation", 6)
	b.add_child(l)
	_image(l, str(s["icone"]), 24.0, str(s["nom"]))
	_mots(l, str(x["nom"]), _a_qui(x), 120.0)
	if terres.litige().get("terre", "") == cle:
		_image(l, "ui/territoires/litige.png", 24.0)
	if x["a"] == "nous":
		_compte(l, "ui/voisins/soldat.png", str(terres.gardes(cle)))
	_compte(l, icone(str(s["donne"])), str(t["jour"]) % roundi(terres.rend(cle)))
	var ecu := _image(l, "ui/voisins/blason_%d_petit.png" % maxi(0, terres.blason(x)), 28.0)
	ecu.modulate.a = 1.0 if x["a"] != "" else 0.0
	_laisser_passer(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _compte(l: Control, chemin: String, mot: String) -> void:
	_image(l, chemin, 16.0)
	_petit(_mot(l, mot)).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _une(boite: Control, cle: String, arg: Dictionary) -> void:
	var x := terres.terre(cle)
	var s := Territoires.sorte(x)
	hud._titre(boite, str(x["nom"]))
	# --- ce qu'elle est : le pays, ce qu'il donne, qui le tient
	var tete := _rangee(boite)
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	_pose(tete, str(s["icone"]), 40.0, str(s["nom"]))
	var mots := VBoxContainer.new()
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.custom_minimum_size.x = 150
	tete.add_child(mots)
	_mot(mots, "%s · %s" % [s["nom"], _a_qui(x)])
	var don := _rangee(mots, 150.0)
	_compte(don, icone(str(s["donne"])), str(t["jour"]) % roundi(terres.rend(cle)))
	if x["a"] == "nous":
		_compte(don, "ui/voisins/soldat.png", str(t["gardes"]) % terres.gardes(cle) if terres.gardes(cle) > 0 else str(t["sans_garde"]))
	if x["a"] != "":
		_image(tete, "ui/voisins/blason_%d.png" % terres.blason(x), 40.0)
	else:
		_image(tete, "ui/territoires/borne.png", 40.0)
	# --- ce qui s'y passe
	var l := terres.litige()
	if l.get("terre", "") == cle:
		var r := _rangee(boite)
		r.name = "Litige"
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		_image(r, "ui/territoires/litige.png", 24.0)
		var reste := maxi(0, roundi(float(l["d"]) - float(l["t"])))
		_petit(_mot(r, Donnees.phrase(str(t["vient"]), [str(diplo.voisin(l["v"])["nom"]), reste, int(l["n"])]), "fruit_2")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if x["a"] in ["", "nous"]:
		_envoyer(boite, cle, x, arg)
	elif not diplo.voisin(x["a"])["vassal"]:
		var non: String = diplo.refus(x["a"], "terre") if not diplo.voisin(x["a"])["alliance"] else str(diplo.humeur(diplo.voisin(x["a"]))["nom"])
		var r := _rangee(boite)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		var b := _bouton(r, str(t["prendre"]), 140, func(): _aller({"v": x["a"], "campagne": "terre", "terre": cle}), non == "")
		b.name = "Prendre"
		if non != "":
			hud.expliquer(b, func(): return non)
	var pied := _rangee(boite)
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	_bouton(pied, str(t["retour"]), 110, func(): _aller({"page": "terres"}))
	if x["a"] == "nous":
		_bouton(pied, str(t["voir"]), 90, func():
			hud.fermer_panneau()
			hud.partie.regarder_terre(cle)).name = "Voir"
	if not terres.garde(cle).is_empty():
		_bouton(pied, str(t["rappeler"]), 130, func():
			if diplo.agir(cle, "rappeler"):
				Sons.interface("ouvrir")).name = "Rappeler"


## Combien d'hommes, ce que coûte la borne, et le temps du chemin.
func _envoyer(boite: Control, cle: String, x: Dictionary, arg: Dictionary) -> void:
	var en := terres.en_route(cle)
	if not en.is_empty():
		var r := _rangee(boite)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		_compte(r, "ui/voisins/soldat.png", "%d · %s" % [int(en["escorte"]), str(t["route"]) % maxi(0, roundi(float(en["d"]) - float(en["t"])))])
		return
	var c: Dictionary = Territoires.conf()["tenir"]
	var non := terres.refus(cle)
	var haut := mini(diplo.au_camp(), terres.places(cle))
	var bas := mini(int(c["garde_min"]), maxi(1, haut))
	var n := clampi(int(arg.get("n", c["garde"])), bas, maxi(bas, haut))
	var r := _rangee(boite)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	_image(r, "ui/voisins/soldat_grand.png", 24.0, str(t["envoyer"]))
	_bouton(r, "-", 30, func(): _aller(arg.merged({"n": n - 1}, true)), n > bas).name = "Moins"
	var compte := _mot(r, str(n))
	compte.custom_minimum_size.x = 24
	compte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bouton(r, "+", 30, func(): _aller(arg.merged({"n": n + 1}, true)), n < haut).name = "Plus"
	if x["a"] == "" and not Etat.creatif:
		for m in c["cout"]:
			_compte(r, icone(m), str(int(c["cout"][m])))
	_chemin(boite, cle, "route", arg, str(t["duree"]) % roundi(diplo.caravanes.duree(cle, "route")))
	var ok := _bouton(boite, str(t["planter" if x["a"] == "" else "renforcer"]), 150, func():
		if diplo.agir(cle, "envoyer", n):
			Sons.interface("ouvrir"), non == "")
	ok.name = "Envoyer"
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if non != "":
		hud.expliquer(ok, func(): return non)
