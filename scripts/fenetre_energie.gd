class_name FenetreEnergie
extends FenetreVoisins
## Fenêtre de la force : électricité (data/courant.json) ou vapeur (data/vapeur.json). En tête, ce qui est donné et ce
## qui est demandé ; puis chaque source, son combustible et son bouton ; puis tout ce qu'elle sert, dans l'ordre que le
## joueur choisit. On l'ouvre en touchant une centrale ou une machine, ou le compte en haut de la vue de la cité.
## La logique est dans scripts/reseau_energie.gd.

var sorte: String
var r: Node2D
var mots: Dictionary


func _init(h: CanvasLayer, quoi: String) -> void:
	super(h)
	sorte = quoi
	r = h.partie.monde.cite.get(quoi)
	mots = r.conf()["textes"]


func remplir(boite: Control, _arg) -> void:
	boite.add_theme_constant_override("separation", 4)
	var bas := _bandeau(boite, str(r.conf()["tableau"]), str(mots["titre"]), 66.0, 20.0)
	_mesure(bas)
	var defile := Defile.new()
	defile.name = "Liste"
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	_titre_de_part(liste, str(mots["sources"]))
	var s: Array = r.sources()
	for x in s:
		_source(liste, x)
	if s.is_empty():
		_rien(liste, str(mots["aucune_source"]))
	_titre_de_part(liste, str(mots["clients"]))
	var c: Array = r.clients()
	if r._eclaire_les_rues():
		_rues(liste)
	for x in c:
		_client(liste, x)
	if c.is_empty() and not r._eclaire_les_rues():
		_rien(liste, str(mots["aucun_client"]))
	defile.custom_minimum_size = Vector2(LARGEUR + 8.0, maxf(80.0, hud.place_fenetre().y - 158.0))
	var pied := _rangee(boite)
	pied.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := _bouton(pied, str(mots["tirer"]), 130, func():
		hud.fermer_panneau()
		hud.partie.ouvrir_vue_haute()
		hud.vue_cite.choisir(str(r.conf()["ligne"]["id"])), r.lignes.connue() and not Etat.invite)
	b.set_meta("tirer", true)
	_refaire(boite)


func _refaire(boite: Control) -> void:
	var refaire := func():
		if is_instance_valid(boite) and hud._panneau_nom == sorte:
			hud._remplir(hud._panneau_arg)
	r.change.connect(refaire, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	boite.tree_exiting.connect(func():
		if r.change.is_connected(refaire):
			r.change.disconnect(refaire))


static func _nom_de(id: String) -> String:
	var nom := str(Donnees.objets[id]["nom"])
	return nom.left(1).to_upper() + nom.substr(1)


static func nombre(x: float) -> String:
	return FenetreEspace.milliers(roundi(x))


func _titre_de_part(liste: Control, texte: String) -> void:
	hud._ligne(liste, texte, "ciel_3", LARGEUR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _rien(liste: Control, texte: String) -> void:
	hud._ligne(liste, texte, "ciel_4", LARGEUR).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ------------------------------------------------------------------ donné, demandé
## Une barre : ce qui est donné sur ce qui est demandé ; en rouge quand il en manque.
func _mesure(bas: Control) -> void:
	var b: Dictionary = r.etat().get("bilan", {})
	var donne := float(b.get("donne", 0.0))
	var veut := float(b.get("veut", 0.0))
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.add_theme_constant_override("separation", 6)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_child(l)
	var gauche := _petit(_mot(l, str(mots["donne"]) % nombre(donne)))
	gauche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gauche.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	var barre := Control.new()
	barre.name = "Mesure"
	barre.custom_minimum_size = Vector2(112, 8)
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barre.tooltip_text = str(mots["peut"]) % nombre(float(b.get("peut", 0.0)))
	barre.draw.connect(func():
		var t := barre.size
		barre.draw_rect(Rect2(Vector2.ZERO, t), Donnees.couleur("nuit_1"))
		barre.draw_rect(Rect2(Vector2.ONE, t - Vector2(2, 2)), Donnees.couleur("gris_1"))
		var part := 0.0 if donne <= 0.0 else 1.0 if veut <= donne else donne / veut
		if part > 0.0:
			var plein := Rect2(Vector2.ONE, Vector2(roundf((t.x - 2.0) * part), t.y - 2.0))
			barre.draw_rect(plein, Donnees.couleur("vegetation_4" if part >= 1.0 else "fruit_2"))
			barre.draw_rect(Rect2(plein.position, Vector2(plein.size.x, 1)), Donnees.couleur("vegetation_5" if part >= 1.0 else "ocre_rouge_4")))
	l.add_child(barre)
	var droite := _petit(_mot(l, str(mots["veut"]) % nombre(veut)))
	droite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	droite.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))


# ------------------------------------------------------------------ une ligne de la fenêtre
## Le dessin du bâtiment sur son socle, son nom, ce qu'il fait ; renvoie [la place des détails, celle du bouton].
func _fiche(liste: Control, dessin: Texture2D, nom: String, dit: String, bien: bool) -> Array:
	var carte := PanelContainer.new()
	carte.add_theme_stylebox_override("panel", _plaque())
	carte.custom_minimum_size.x = LARGEUR
	liste.add_child(carte)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	carte.add_child(l)
	var fond: TextureRect = hud._vignette(l)
	fond.custom_minimum_size = Vector2(38, 36)
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	fond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vue := TextureRect.new()
	vue.texture = dessin
	vue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vue.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vue.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	fond.add_child(vue)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	l.add_child(col)
	var large := LARGEUR - 150.0
	_a_l_encre(hud._ligne(col, nom, "ciel_4", large)).add_theme_font_size_override("font_size", 10)
	var mot := _petit(hud._ligne(col, dit, "ciel_4", large))
	_a_l_encre(mot)
	if not bien:
		mot.add_theme_color_override("font_color", hud._encre("fruit_2"))
	var geste := VBoxContainer.new()
	geste.custom_minimum_size.x = 82
	geste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_child(geste)
	return [col, geste, carte]


## La première image du bâtiment, comme sur la carte.
static func _dessin(id: String) -> Texture2D:
	var s: Dictionary = Donnees.objets[id]["sprite"]
	var t := Donnees.texture(str(s["feuille"]))
	var cadre := Vector2(float(s["cadre"][0]), float(s["cadre"][1]))
	if t.get_size().x <= cadre.x + 1.0 and t.get_size().y <= cadre.y + 1.0:
		return t
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = Rect2(Vector2.ZERO, cadre)
	return a


func _source(liste: Control, x: Dictionary) -> void:
	var facons: Array = x["b"].get("brule", [])
	var va: bool = x["cle"] in r.etat().get("marche", [])
	var jours: float = r.autonomie(x)
	var garde := float(x["b"].get("garde", 0.0))
	var dit := "marche" if va else "arretee" if not r.allumee(x) else "attend_jour" if r.attend_le_jour(x) else "vide" if jours <= 0.0 else "repos"
	if garde > 0.0 and dit != "arretee":
		dit = "garde_donne" if va else "garde_recharge" if x["cle"] in r.etat().get("recharge", []) else "garde_vide" if r.charge(x) <= 0.0 else "garde_repos"
	var places := _fiche(liste, _dessin(x["id"]), _nom_de(x["id"]), str(mots[dit]), not dit in ["vide", "garde_vide"])
	places[2].set_meta("source", x["cle"])
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 3)
	places[0].add_child(l)
	_image(l, str(r.conf()["icone"]), 11.0)
	var donne: float = float(x["b"]["avant"]) if x["cle"] in r.etat().get("jour_et_nuit", []) else float(x["b"]["produit"])
	_a_l_encre(_petit(_mot(l, nombre(donne))))
	for f in facons:
		for id in f:
			_image(l, Donnees.icone_ressource(id), 11.0, Donnees.nom_ressource(id))
	if garde > 0.0:
		_jauge(l, 1.0 if Etat.creatif else r.charge(x) / garde)
	elif x["b"].get("jour", false):
		_a_l_encre(_petit(_mot(l, str(mots["sans_fin" if x["cle"] in r.etat().get("jour_et_nuit", []) else "le_jour"]))))
	elif facons.is_empty():
		_a_l_encre(_petit(_mot(l, str(mots["sans_fin"]))))
	elif jours < INF:
		var j := _a_l_encre(_petit(_mot(l, str(mots["jours"]) % JaugePoids.nombre(floorf(jours * 10.0) / 10.0 if jours < 10.0 else floorf(jours)))))
		if jours < float(r.conf()["alerte_jours"]):
			j.add_theme_color_override("font_color", hud._encre("fruit_2"))
	var b := _bouton(places[1], str(mots["eteindre" if r.allumee(x) else "allumer"]), 78, func():
		Sons.interface("ouvrir")
		r.regler(x["cle"], 0 if r.allumee(x) else 1))
	b.set_meta("regler", x["cle"])


## Ce que gardent les accumulateurs : une petite barre et son pourcentage.
func _jauge(l: Control, part: float) -> void:
	var barre := Control.new()
	barre.name = "Charge"
	barre.custom_minimum_size = Vector2(46, 7)
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barre.draw.connect(func():
		var t := barre.size
		barre.draw_rect(Rect2(Vector2.ZERO, t), Donnees.couleur("nuit_1"))
		barre.draw_rect(Rect2(Vector2.ONE, t - Vector2(2, 2)), Donnees.couleur("gris_1"))
		barre.draw_rect(Rect2(Vector2.ONE, Vector2(roundf((t.x - 2.0) * part), t.y - 2.0)), Donnees.couleur("vegetation_4" if part > 0.2 else "fruit_2")))
	l.add_child(barre)
	_a_l_encre(_petit(_mot(l, str(mots["pleine_a"]) % floori(part * 100.0))))


func _client(liste: Control, x: Dictionary) -> void:
	var sert: bool = r.sert(x["cle"]) or Etat.creatif and r.connu()
	var dit := "eteint" if r.ordre(x["cle"]) == 2 else "servi" if sert else "coupe_court" if r.relie(x["cle"]) else "sans_ligne"
	var places := _fiche(liste, _dessin(x["id"]), _nom_de(x["id"]), str(mots[dit]), dit in ["servi", "eteint"])
	places[2].set_meta("client", x["cle"])
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 3)
	places[0].add_child(l)
	_image(l, str(r.conf()["icone"]), 11.0)
	_a_l_encre(_petit(_mot(l, nombre(float(x["b"]["demande"])))))
	_choix(places[1], x["cle"])


## Toutes les rues d'un coup : combien d'habitants ont le courant, et combien de rues attendent leur ligne.
func _rues(liste: Control) -> void:
	var gens: Dictionary = r._gens_des_rues()
	var total: int = r.cite.population()
	if total <= 0:
		return
	var loin := gens.keys().filter(func(k): return not r.groupes().any(func(g): return not g["sources"].is_empty() and g["rues"].any(func(q): return q["k"] == k))).size()
	var part: float = 1.0 if Etat.creatif and r.connu() else float(r.etat().get("part", 0.0))
	var dit := str(mots["rues_servies"]) % [nombre(total * part), nombre(total)]
	if r.ordre("rues") == 2:
		dit = str(mots["eteint"])
	var places := _fiche(liste, _dessin("immeuble"), str(mots["rues"]), dit, part >= 0.95 or r.ordre("rues") == 2)
	places[2].set_meta("client", "rues")
	if loin > 0 and not Etat.creatif:
		var mot := _a_l_encre(_petit(_mot(places[0], Langue.n(loin, "%d rue sans ligne", "%d rues sans ligne"))))
		mot.add_theme_color_override("font_color", hud._encre("fruit_2"))
	_choix(places[1], "rues")


## D'abord, ensuite, coupé : un bouton qui passe de l'un à l'autre.
func _choix(boite: Control, quoi: String) -> void:
	var o: int = r.ordre(quoi)
	var b := _bouton(boite, str(mots["ordre"][o]), 78, func():
		Sons.interface("ouvrir")
		r.regler(quoi, (o + 1) % 3))
	b.set_meta("regler", quoi)
