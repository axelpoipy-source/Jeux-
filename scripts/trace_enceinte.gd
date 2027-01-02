extends Control
## Tracer une palissade (demande d'Axel du 24/12 : « faut qu'on puisse faire le tour, faut qu'il y ait
## une porte »). On arrive sur un tour tout fait autour du village ; le doigt en dessine un autre s'il
## préfère, une touche sur un bout droit y met une porte (ou l'enlève), la gomme retire ce qui est tracé
## comme ce qui est déjà planté. Rien n'est payé ici : chaque section devient un plan, monté ensuite.
## Même geste à pied et vu d'en haut, en survie et en mode créatif. Règles : scripts/enceinte.gd ;
## textes et réglages : data/clotures.json.

var hud: CanvasLayer = null
var actif := false
var famille := ""
var neuf: Dictionary = {}                # case -> "section" ou "porte" ; peut remplacer ce qui est déjà planté
var gomme := false
var boutons: Dictionary = {}             # "tour", "reprendre", "gomme", "confirmer", "annuler"
var _barre: HBoxContainer = null
var _mot: Label = null
var _prix: HBoxContainer = null
var _passe: Array = []                   # états d'avant, pour revenir en arrière
var _propose := false                    # le tour proposé, que rien n'a encore touché
var _tenu := false
var _appui := Vector2.INF                # premier point du geste, tant que le doigt n'a pas glissé
var _trait: Array = []                   # cases du trait en cours
var _pointeur := Vector2.ZERO
var _refus: Dictionary = {}              # cases où l'on n'a pas pu planter, montrées en rouge
var _calque: Node2D = null
var _zone: ZonePose = null
var _zoom_avant := 0.0
var _betes := 0                          # enclos fermé : combien de bêtes son herbe nourrit
var _des_yeux := false                   # par les yeux du personnage : on trace au bout du regard, en marchant
var _appui_sol := Vector2.INF
var _etat := ""                          # "fermee", "ouverte", "sans_porte" ou ""


func textes() -> Dictionary:
	return (Enceinte.famille(famille).get("textes", {}) as Dictionary).merged(Donnees.clotures["textes"])


## Un enclos à bêtes (une famille qui ne défend pas) se trace où l'on veut, sans tour proposé.
func _enclos() -> bool:
	return not Enceinte.famille(famille).get("defense", false)


## Le bord de ce qu'on ferme : autour du village pour une palissade, autour de rien pour un enclos.
func _bord() -> Array:
	if _enclos():
		var z := enceinte().enferme(neuf.keys(), existe, int(Elevage.conf("jour")["cases_par_bete"]))
		_betes = Elevage.nourries(z.get("cases", {}).size())
		return z.get("bord", [])
	return enceinte().fermerait(_centre(), existe)


func enceinte() -> Enceinte:
	return hud.partie.monde.clotures(famille)


## Un canal, un fossé : couché au sol, sans porte, il n'enferme rien.
func _au_sol() -> bool:
	return Enceinte.famille(famille).get("au_sol", false)


## La grille d'eau : ni porte, ni tour, elle barre les passages à gué du rempart.
func _sans_porte() -> bool:
	return Enceinte.famille(famille).get("sans_porte", false)


## Le tour proposé : autour du village pour une palissade, autour de la palissade pour un fossé.
func _propose_un_tour() -> bool:
	return not _enclos() or Enceinte.famille(famille).has("tour")


func _canal() -> bool:
	return famille.begins_with("canal")


## L'eau du tracé, comme si tout était déjà bâti : {"coule", "prises"}.
var _eau: Dictionary = {}
var _arrosees := 0


func _suivre_l_eau() -> void:
	var en: Canaux = enceinte()
	en.a_jour()
	var cases := neuf.duplicate()
	cases.merge(en.murs)
	cases.merge(en.plans)
	_eau = en.courant(cases)
	_etat = ""
	if not neuf.is_empty():
		_etat = "coule" if neuf.keys().all(func(k): return _eau["coule"].has(k)) else "sec"
	_arrosees = 0
	var champs: Champs = hud.partie.monde.champs
	for c in champs.cases:
		if en.arrose(champs.centre(c), _eau["coule"]):
			_arrosees += 1


func configurer(h: CanvasLayer) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_barre = HBoxContainer.new()
	_barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barre.add_theme_constant_override("separation", 6)
	_barre.visible = false
	add_child(_barre)
	var t := textes()
	_creer("annuler", "ui/icone_annuler.png", Langue.t("Annuler"), arreter)
	_creer("reprendre", "ui/clotures/reprendre.png", t["reprendre"], reprendre)
	_creer("gomme", "ui/creatif/gomme.png", t["gomme"], func(): _choisir_gomme(not gomme))
	boutons["gomme"].toggle_mode = true
	_creer("tour", "ui/clotures/tour.png", t["tour"], func(): proposer(true))
	_creer("confirmer", "ui/icone_confirmer.png", Langue.t("Valider"), valider)
	_prix = HBoxContainer.new()
	_prix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barre.add_child(_prix)
	_mot = Label.new()
	_mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mot.add_theme_font_size_override("font_size", 8)
	_mot.add_theme_color_override("font_color", Donnees.couleur("ciel_4"))
	_mot.add_theme_stylebox_override("normal", hud._etiquette.get_theme_stylebox("panel"))
	_mot.visible = false
	add_child(_mot)


func _creer(nom: String, icone: String, aide: String, action: Callable) -> void:
	var b := Button.new()
	b.icon = Donnees.texture(icone)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = aide
	b.pressed.connect(action)
	_barre.add_child(b)
	boutons[nom] = b


# ------------------------------------------------------------------ ouvrir, fermer
func commencer(f: String) -> void:
	arreter()
	var p: Node = hud.partie
	famille = f
	actif = true
	neuf = {}
	_passe = []
	_refus = {}
	gomme = false
	boutons["gomme"].set_pressed_no_signal(false)
	enceinte().a_jour()
	p.humain.annuler()
	hud._fermer_bulle_plan()
	_calque = Node2D.new()
	_calque.z_index = 50
	_calque.draw.connect(_dessiner)
	p.monde.objets.add_child(_calque)
	_zone = ZonePose.new()
	_zone.z_index = 49
	p.monde.objets.add_child(_zone)
	if _partout():
		_zone.montrer([], _centre())
	else:
		var z := enceinte().zone(famille)
		_zone.montrer([z[0], 0.0, z[1]], z[0])
	boutons["tour"].visible = _propose_un_tour()
	if _propose_un_tour() and (_sans_porte() or enceinte().murs.is_empty() and enceinte().plans.is_empty()):
		proposer(false)
	_des_yeux = hud.par_ses_yeux()
	if not p.vue_haute and not _des_yeux:
		_zoom_avant = p._zoom_cible
		p.regard_trace = _centre()
		p._zoom_cible = _zoom_pour(_cadre())
		p.joystick.visible = false
	_changer()


func arreter() -> void:
	if not actif:
		return
	actif = false
	_tenu = false
	_mot.visible = false
	_barre.visible = false
	for n in [_calque, _zone]:
		if is_instance_valid(n):
			n.hide()
			n.queue_free()
	var p: Node = hud.partie
	if not is_nan(p.regard_trace.x):
		p.regard_trace = Vector2(NAN, NAN)
		p._zoom_cible = _zoom_avant
		p.joystick.visible = true


## En mode créatif, on plante où l'on veut, et c'est fait tout de suite.
func _partout() -> bool:
	return Etat.creatif


func _centre() -> Vector2:
	var f: Node = hud.partie.camp.feu()
	if _enclos():
		var h: Vector2 = hud.partie.humain.position
		var z := enceinte().zone(famille)
		return h if _partout() or z.is_empty() else z[0] + (h - z[0]).limit_length(float(z[1]))
	return f.position if f != null and (not _partout() or f.position.distance_to(hud.partie.humain.position) < 400.0) else hud.partie.humain.position


## Ce qu'il faut voir : le tracé et ce qui est déjà planté.
func _cadre() -> Rect2:
	var r := Rect2(_centre(), Vector2.ZERO).grow(90.0)
	for k in neuf.keys() + ([] if _enclos() else enceinte().plans.keys()):
		r = r.expand(Enceinte.centre_de(k))
	return r


func _zoom_pour(r: Rect2) -> float:
	var ecran: Vector2 = hud.get_viewport().get_visible_rect().size
	var res := Donnees.zoom_min()
	for z in Donnees.zoom_niveaux():
		if z <= _zoom_avant and r.size.x * z < ecran.x * 0.96 and (r.size.y + 60.0) * z < ecran.y * 0.8:
			res = maxf(res, z)
	return res


# ------------------------------------------------------------------ le tracé
func existe(k: Vector2i) -> bool:
	return neuf.has(k) or enceinte()._existe(k)


func _porte(k: Vector2i) -> bool:
	return neuf[k] == "porte" if neuf.has(k) else enceinte().a(k).get("porte", false)


func _retenir() -> void:
	_passe.append([neuf.duplicate(), _propose])
	if _passe.size() > 40:
		_passe.pop_front()


func reprendre() -> void:
	if _passe.is_empty():
		return
	var e: Array = _passe.pop_back()
	neuf = e[0]
	_propose = e[1]
	_refus = {}
	_changer()


## Le tour du village, tout tracé, avec sa porte.
func proposer(a_la_demande: bool) -> void:
	if a_la_demande:
		_retenir()
		_choisir_gomme(false)
	var en := enceinte()
	if _sans_porte():
		neuf = {}
		for k in en.passages_d_eau(famille, _partout()):
			neuf[k] = "section"
		_finir_proposition(a_la_demande)
		return
	var camp: Node = hud.partie.camp
	var rects := []
	for o in camp.batiments():
		if not o.def.has("aquatique") and hud.partie.monde.eau_a(o.position) == 0:
			rects.append(camp._rect_objet(o))
	for o in camp.chantiers():
		if en._de(o).is_empty():
			rects.append(camp._rect_objet(o))
	var cite: Node2D = hud.partie.monde.cite
	if cite != null and cite.existe():
		for l in cite.lots():
			rects.append(cite.zone_de(l))
	neuf = {}
	var liste := en.tour(rects, _centre(), _partout())
	for k in liste:
		if not en._existe(k) and en.posable(k, _partout(), famille)["ok"]:
			neuf[k] = "section"
	for k in en.portes_pour(liste, existe):
		if neuf.has(k):
			neuf[k] = "porte"
	_finir_proposition(a_la_demande)


func _finir_proposition(a_la_demande: bool) -> void:
	_propose = true
	_refus = {}
	_changer()
	if neuf.is_empty() and a_la_demande:
		_dire(textes().get("sans_tour", textes()["rien"]), _centre())


func _choisir_gomme(oui: bool) -> void:
	gomme = oui
	boutons["gomme"].set_pressed_no_signal(oui)
	_refus = {}
	_changer()


func _ajouter(k: Vector2i) -> void:
	if existe(k):
		_trait.append(k)
		return
	var v := enceinte().posable(k, _partout(), famille)
	if not v["ok"]:
		_refus[k] = true
		if v["raison"] != "":
			_dire(v["raison"], Enceinte.centre_de(k))
		return
	# un coin de trop dans un trait en biais : la diagonale suffit
	if _trait.size() >= 2:
		var avant: Vector2i = _trait[-1]
		var d: Vector2i = k - _trait[-2]
		if maxi(absi(d.x), absi(d.y)) == 1 and neuf.get(avant, "") == "section" and _passe[-1][0].has(avant) == false:
			neuf.erase(avant)
			_trait.pop_back()
	neuf[k] = "section"
	_trait.append(k)


func _tracer_jusqu_a(p: Vector2) -> void:
	var k := Enceinte.case_de(p)
	var chemin := []
	Enceinte._ligne(chemin, _trait[-1] if not _trait.is_empty() else k, k)
	for v in chemin:
		if gomme:
			_effacer(v)
			_trait = [v]
		elif _trait.is_empty() or _trait[-1] != v:
			_ajouter(v)
	if not gomme and not _trait.is_empty() and _trait[-1] != k:
		_trait.append(k)            # on passe par-dessus un obstacle, le trait reprend derrière lui
	_changer()


## Ce qui n'est que tracé s'oublie ; ce qui est planté ou en plan se retire et rend son bois.
func _effacer(k: Vector2i) -> void:
	if neuf.has(k):
		neuf.erase(k)
		return
	var e := enceinte().a(k)
	if e.is_empty() or not is_instance_valid(e["o"]) or e["o"].is_queued_for_deletion() or e["o"] in hud.partie.monde.vivant.murs:
		return
	var camp: Node = hud.partie.camp
	if _partout():
		Creatif.gommer(hud.partie, e["o"])
	elif e["o"].chantier.is_empty():
		camp.deconstruire(e["o"])
	else:
		camp.demonter(e["o"])
	enceinte().a_jour()


## La section la plus proche du doigt, à une case près.
func _sous(p: Vector2) -> Vector2i:
	var c := Enceinte.case_de(p)
	var res := Vector2i.MAX
	var note := Enceinte.pas() * 1.2
	for dy in range(-1, 3):              # le mur est haut : on touche souvent son sommet
		for dx in range(-1, 2):
			var k := c + Vector2i(dx, dy)
			if existe(k):
				var d := Vector2(p - Enceinte.centre_de(k) + Vector2(0, float(Enceinte.famille(famille)["haut_u"]) * 0.3)).length()
				if d < note:
					note = d
					res = k
	return res


func _toucher(p: Vector2) -> void:
	var k := _sous(p)
	if gomme:
		_effacer(k if k != Vector2i.MAX else Enceinte.case_de(p))
	elif k == Vector2i.MAX:
		_trait = []
		_ajouter(Enceinte.case_de(p))
	elif _au_sol() or _sans_porte():
		pass
	elif _porte(k):
		_remettre(k, "section")
	elif Enceinte.droite(k, existe) == "":
		_dire(textes()["porte_droite"], Enceinte.centre_de(k))
	elif [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return existe(k + d) and _porte(k + d)):
		_dire(textes()["porte_droite"], Enceinte.centre_de(k))
	else:
		_remettre(k, "porte")
	_propose = false
	_changer()


func _remettre(k: Vector2i, role: String) -> void:
	var e := enceinte().a(k)
	if not e.is_empty() and e["porte"] == (role == "porte"):
		neuf.erase(k)               # il est déjà planté ainsi
	else:
		neuf[k] = role


## Après chaque geste : l'enceinte est-elle fermée, a-t-elle une porte, combien de bois ?
func _changer() -> void:
	if not actif:
		return
	_calque.queue_redraw()
	_etat = ""
	if _canal():
		_suivre_l_eau()
	elif _au_sol():
		pass
	elif not neuf.is_empty() or not enceinte().murs.is_empty() or not enceinte().plans.is_empty():
		var bord := _bord()
		_etat = _ouverte() if bord.is_empty() else "fermee" if bord.any(_porte) else "sans_porte"
	for e in _prix.get_children():
		e.queue_free()
	var cout := prix()
	if not cout.is_empty() and not _partout():
		hud._rangee_ressources(_prix, cout, "ciel_4")
	boutons["reprendre"].disabled = _passe.is_empty()
	boutons["confirmer"].modulate.a = 1.0 if not neuf.is_empty() and _etat != "sans_porte" else 0.45


## S'il ne manque que de barrer une rivière à gué, on le dit : c'est l'affaire de la grille.
func _ouverte() -> String:
	if _enclos() or _sans_porte():
		return "ouverte"
	var en := enceinte()
	return "ouverte" if en.fermerait(_centre(), func(k): return existe(k) or en.a_gue(k)).is_empty() else "ouverte_eau"


func prix() -> Dictionary:
	var f := Enceinte.famille(famille)
	var res := {}
	for k in neuf:
		var c: Dictionary = hud.partie.camp.recette(str(f["recette_porte" if neuf[k] == "porte" else "recette"])).get("cout", {})
		for id in c:
			res[id] = int(res.get(id, 0)) + int(c[id])
	return res


## Un tour qu'on vient de fermer à la main reçoit sa porte : on ne s'enferme jamais.
func _donner_une_porte() -> void:
	if _au_sol() or _sans_porte():
		return
	var bord := _bord()
	if bord.is_empty() or bord.any(_porte):
		return
	for k in enceinte().portes_pour(bord.filter(func(q): return neuf.has(q)) if _enclos() else bord, existe):
		_remettre(k, "porte")


func valider() -> void:
	if neuf.is_empty():
		_dire(textes()["rien"], _centre())
		return
	if _etat == "sans_porte":
		_dire(textes()["sans_porte"], _centre())
		return
	var liste := []
	for k in neuf:
		liste.append([k.x, k.y, neuf[k] == "porte"])
	var f := famille
	arreter()
	Sons.interface("ouvrir")
	hud.partie.camp.poser_enceinte(f, liste)


func _dire(texte: String, p: Vector2) -> void:
	hud.phrase_au_point(texte, p)


# ------------------------------------------------------------------ entrées
## Appelée par hud._unhandled_input ; vrai si l'évènement est pris.
func entree(event: InputEvent) -> bool:
	if not actif or hud._panneau != null:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("menu"):
			arreter()
			return true
		if _des_yeux:
			if event.is_action("agir"):
				valider()
			elif event.keycode == KEY_BACKSPACE:
				reprendre()
			elif event.is_action("tri"):
				_choisir_gomme(not gomme)
			elif event.is_action("camp") and boutons["tour"].visible:
				proposer(true)
			else:
				return false
			return true
		return ["agir", "utiliser", "suivant"].any(func(a): return event.is_action(a))
	if _des_yeux and event is InputEventMouse and not hud.partie.vue3d.regard.tenue():
		return false                 # le doigt tourne la tête ; c'est le bouton de l'outil qui trace
	if event is InputEventMouseMotion:
		_pointeur = event.position
		if _tenu:
			_glisser()
		return true
	if not (event is InputEventMouseButton):
		return false
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			arreter()
		return true
	if event.button_index != MOUSE_BUTTON_LEFT:
		return false
	_pointeur = event.position
	if event.pressed:
		_poser(event.position)
	elif _tenu:
		_lever(event.position)
	return true


func _poser(ou: Vector2) -> void:
	_tenu = true
	_appui = ou
	_appui_sol = hud._point_du_monde(ou)
	_trait = []
	_refus = {}
	_retenir()


func _lever(ou: Vector2) -> void:
	if _tenu:
		_tenu = false
		if _appui != Vector2.INF:
			_toucher(hud._point_du_monde(ou))
		elif not gomme:
			_donner_une_porte()
			_changer()
		if _passe[-1][0] == neuf:
			_passe.pop_back()
			_changer()


## Le bouton de l'outil, au téléphone : tenu, il trace au bout du regard.
func poser_la_main() -> void:
	if actif and not _tenu:
		_poser(hud._visee().milieu())


func lever_la_main() -> void:
	if actif:
		_lever(hud._visee().milieu())


## Par ses yeux, le trait suit ce que montre le milieu de l'écran, qu'on tourne la tête ou qu'on marche.
func _suivre_le_regard() -> void:
	if not _tenu:
		return
	var p: Vector2 = hud._point_du_monde(hud._visee().milieu())
	if _appui != Vector2.INF:
		if p.distance_to(_appui_sol) < Enceinte.pas() * 0.7:
			return
		if _propose and not gomme:
			neuf = {}
			_propose = false
		_appui = Vector2.INF
		_tracer_jusqu_a(_appui_sol)
	if _trait.is_empty() or Enceinte.case_de(p) != _trait[-1]:
		_tracer_jusqu_a(p)


func _glisser() -> void:
	if _appui != Vector2.INF:
		if _pointeur.distance_to(_appui) < float(Donnees.cite["vue"]["toucher_px"]):
			return
		if _propose and not gomme:
			neuf = {}                # le joueur préfère le sien
			_propose = false
		_tracer_jusqu_a(hud._point_du_monde(_appui))
		_appui = Vector2.INF
	_tracer_jusqu_a(hud._point_du_monde(_pointeur))


## Un second doigt se pose pour zoomer : le trait commencé s'oublie.
func lacher() -> void:
	if _tenu:
		_tenu = false
		reprendre()


func _process(delta: float) -> void:
	if not actif:
		return
	var p: Node = hud.partie
	if p == null or p.monde == null or p.humain == null or not is_instance_valid(_calque) or not p.placement.is_empty():
		arreter()
		return
	var montre: bool = hud._panneau == null
	_barre.visible = montre
	_mot.visible = montre
	if not montre:
		return
	if _des_yeux:
		if not hud.par_ses_yeux():
			arreter()
			return
		_suivre_le_regard()
		_placer()
		return
	# près du bord, le trait en cours emmène le regard ; au clavier, il se promène
	var ecran: Vector2 = get_viewport().get_visible_rect().size
	var d := Input.get_vector("gauche", "droite", "haut", "bas") if InputMap.has_action("haut") else Vector2.ZERO
	if _tenu and _appui == Vector2.INF:
		var m := ecran.y * 0.09
		d = Vector2(float(_pointeur.x > ecran.x - m) - float(_pointeur.x < m), float(_pointeur.y > ecran.y - m) - float(_pointeur.y < m))
	if d != Vector2.ZERO:
		var v := d * 220.0 * delta / maxf(0.01, Engine.time_scale)
		if p.vue_haute:
			p.deplacer_regard(v)
		else:
			p.regard_trace = _centre() + (p.regard_trace + v - _centre()).limit_length(500.0)
		if _tenu:
			_tracer_jusqu_a(hud._point_du_monde(_pointeur))
	_placer()


func _placer() -> void:
	var t := textes()
	if _etat == "coule" and _arrosees > 0:
		t["coule"] = str(t["coule_champs"]) % _arrosees
	if _etat == "fermee" and _enclos():
		t["fermee"] = str(t["fermee"]) % _betes
	_mot.text = str(t["aide_gomme"]) if gomme else str(t[_etat]) if _etat != "" and not _propose and not _tenu else str(t["aide"])
	var c := float(Donnees.camp["placement"]["bouton_souris" if hud._souris else "bouton_doigt"])
	for b in boutons.values():
		b.custom_minimum_size = Vector2(c, c)
	_barre.reset_size()
	if _des_yeux:      # la souris mène le regard : chaque bouton a sa touche
		_mot.text += "\n" + (str(t["touches_yeux"]) % [Donnees.touche_de("agir"), Donnees.touche_de("tri")] if hud._souris else str(t["bouton_yeux"]))
	_mot.reset_size()
	var e: Vector2 = hud._taille_ecran()
	_barre.position = Vector2((e.x - _barre.size.x) / 2.0, e.y - _barre.size.y - 6.0).round()
	_mot.position = Vector2((e.x - _mot.size.x) / 2.0, _barre.position.y - _mot.size.y - 4.0).round()


# ------------------------------------------------------------------ dessin
func _dessiner() -> void:
	if not is_instance_valid(_calque):
		return
	var e: Transform2D = Transform2D.IDENTITY
	for k in _refus:
		_calque.draw_rect(e * Rect2(Enceinte.centre_de(k) - Vector2(9, 9), Vector2(18, 18)), Color(Donnees.couleur("ocre_rouge_4"), 0.4))
	if _canal():
		_dessiner_arrosage()
	var liste := neuf.keys()
	liste.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x)
	for k in liste:
		if _canal():
			_dessiner_canal(k)
			continue
		if _au_sol():
			var siens := func(q): return neuf.has(q) or enceinte().a(q).get("famille", "") == famille
			for v in Fosses.vues(famille, k, enceinte().liens(k, siens)):
				_calque.draw_texture(v[0], Enceinte.centre_de(k) + v[1], Color(1, 1, 1, 0.8))
			continue
		var porte: bool = neuf[k] == "porte"
		var bras: Array = enceinte().liens(k, existe).filter(func(d): return not _porte(k + d) if existe(k + d) else true)
		for im in Enceinte.images(famille, porte, bras, Enceinte.axe_pour(k, existe), false, 0, false):
			_calque.draw_texture(im[0]["texture"], Enceinte.centre_de(k) + im[1] - im[0]["pied"], Color(1, 1, 1, 0.78) if not porte else Color(1.15, 1.1, 1.0, 0.95))


func _dessiner_canal(k: Vector2i) -> void:
	var plein: bool = _eau.get("coule", {}).has(k)
	var teinte := Color(1, 1, 1, 0.85) if plein else Color(1, 1, 1, 0.6)
	for v in Canaux.vues(k, enceinte().liens(k, existe), plein, _eau.get("prises", {}).get(k, Vector2i.ZERO), 0, famille):
		_calque.draw_texture(v[0], Enceinte.centre_de(k) + v[1], teinte)


## Ce que l'eau du tracé atteindrait : le champ en bleu, d'une seule nappe (jamais de quadrillage).
func _dessiner_arrosage() -> void:
	var champs: Champs = hud.partie.monde.champs
	for c in champs.cases:
		if enceinte().arrose(champs.centre(c), _eau.get("coule", {})):
			_calque.draw_rect(champs.rect(c), Color(Donnees.couleur("eau_2"), 0.4))
