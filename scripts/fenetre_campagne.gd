class_name FenetreCampagne
extends FenetreVoisins
## Les fenêtres d'une campagne (Axel, 25/12) : préparer le départ (combien, quelle marche, combien de vivres, avec
## qui), tenir un siège, dire à quelles conditions on fait la paix. Ouvertes par scripts/fenetre_voisins.gd avec
## {"v", "campagne": id, …}, {"v", "page": "siege"} ou {"v", "page": "paix"}. Règles : scripts/campagne.gd.

var guerre: Campagne
var t: Dictionary
var _phrase: Label


func _init(h: CanvasLayer) -> void:
	super(h)
	guerre = diplo.guerre
	t = Campagne.conf()["textes"]


func _dire(texte: String) -> void:
	_phrase.text = texte


## La ligne où se lit ce qu'on vient de toucher.
func _ecrire_ici(boite: Control, texte: String, haut := 20.0) -> void:
	_phrase = _petit(hud._ligne(boite, texte, "ciel_4", LARGEUR))
	_phrase.name = "Phrase"
	_phrase.custom_minimum_size.y = haut
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_phrase.add_theme_constant_override("line_spacing", -4)


## Une image à toucher, sur la plaque claire de l'âge ; « mot » : quelques lettres à côté.
func _carreau(l: Control, nom: String, chemin: String, la: bool, action: Callable, mot := "", large := 32.0) -> Button:
	var b := Button.new()
	b.name = nom
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(large, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(e, _plaque(la))
	l.add_child(b)
	var r := HBoxContainer.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 1)
	b.add_child(r)
	if chemin != "":
		_image(r, chemin, 24.0)
	if mot != "":
		var m := _a_l_encre(_petit(_mot(r, mot)))
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_laisser_passer(r)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(action)
	return b


func _groupe(boite: Control, large: float) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.custom_minimum_size.x = large
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.add_theme_constant_override("separation", 3)
	boite.add_child(l)
	return l


# ------------------------------------------------------------------ le départ
func preparer(boite: Control, arg: Dictionary) -> void:
	var cle := str(arg["v"])
	var id := str(arg["campagne"])
	var x: Dictionary = diplo.voisin(cle)
	var c := Campagne.conf()
	var au_camp: int = diplo.au_camp()
	var vers := cle                               # chez eux, ou sur une terre qu'ils tiennent
	if id == "terre":
		vers = str(arg.get("terre", ""))
		if not vers in diplo.terres.de(cle):
			vers = str(diplo.terres.de(cle)[0])
		arg = arg.merged({"terre": vers}, true)
	var image := _enseigne(boite, x, Langue.t("%s : %s") % [diplo.action(id)["nom"], x["nom"]] if vers == cle else str(Territoires.conf()["textes"]["campagne"]) % str(diplo.terres.terre(vers)["nom"]), 74.0)
	_camp(image, "ui/voisins/blason_0.png", str(au_camp), 4.0)
	_camp(image, blason(x), guerre.dit_guerriers(x) if vers == cle else "~%d" % maxi(1, roundi(float(guerre.estime(x)[1]) * float(diplo.action(id)["difficulte"]))), LARGEUR - 6.0 - 64.0)
	var pris := _groupe(image, 178.0)
	pris.position = Vector2(64, 36)
	_prises(pris, diplo.butin(x, id, au_camp))
	var par := str(arg.get("par", ""))
	var moyens: Array = diplo.caravanes.moyens(vers)
	var choisi := func(plus: Dictionary): _aller(arg.merged(plus, true))
	# --- combien, avec qui, et qui sait ce qu'il y a en face
	var mini_: int = diplo.soldats_min(id)
	au_camp = mini(au_camp, diplo.soldats_max(id))
	var n := clampi(int(arg.get("n", au_camp)), mini(mini_, au_camp), au_camp)
	var pas := 1 if au_camp <= 20 else 5 if au_camp <= 100 else 10
	var haut := _rangee(boite)
	var combien := _groupe(haut, 152.0)
	_image(combien, "ui/voisins/soldat_grand.png", 24.0, str(t["soldats"]))
	_bouton(combien, "-", 30, func(): choisi.call({"n": maxi(mini_, n - pas)}), n > mini_).name = "Moins"
	var compte := _mot(combien, str(n))
	compte.custom_minimum_size.x = 30
	compte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bouton(combien, "+", 30, func(): choisi.call({"n": mini(au_camp, n + pas)}), n < au_camp).name = "Plus"
	var aussi := _groupe(haut, 152.0)
	var avec: bool = arg.get("allies", false) and not diplo.allies().is_empty()
	var amis: int = diplo.renforts()
	var b := _carreau(aussi, "Allies", "ui/campagne/allies.png", avec, func():
		if amis <= 0:
			_dire(str(t["sans_allies"]))
		else:
			choisi.call({"allies": not avec, "dit": str(t["aide_allies"]) % amis}), "+%d" % amis if amis > 0 else "", 58.0)
	b.modulate.a = 1.0 if amis > 0 else 0.6
	if not guerre.connu(x):
		var non: String = diplo.refus(cle, "eclaireurs")
		_carreau(aussi, "Eclaireurs", "ui/campagne/eclaireurs.png", false, func():
			if non != "":
				_dire(non)
			elif diplo.agir(cle, "eclaireurs"):
				Sons.interface("ouvrir"), "?", 46.0)
	# --- la marche et les vivres
	var bas := _rangee(boite)
	var allure := str(arg.get("allure", "jour"))
	var marches := _groupe(bas, 152.0)
	for m in c["marches"]:
		_carreau(marches, "Marche_" + str(m["id"]), str(m["icone"]), m["id"] == allure, func(): choisi.call({"allure": m["id"], "dit": "%s. %s" % [m["nom"], m["aide"]]}), "", 44.0)
	var jours := int(arg.get("jours", c["vivres"]["defaut"]))
	var vivres := _groupe(bas, 152.0)
	_image(vivres, "ui/campagne/sac.png", 24.0, str(t["vivres"]))
	for j in c["vivres"]["jours"]:
		var faut := guerre.rations(n, int(j))
		var assez: bool = Etat.creatif or float(Etat.cite["vivres"]) >= faut
		var k := _carreau(vivres, "Vivres_%d" % int(j), "", int(j) == jours, func():
			if assez:
				choisi.call({"jours": int(j), "dit": str(t["aide_vivres"]) % [faut, int(j)]})
			else:
				_dire(str(t["sans_vivres"])), str(t["jours"]) % int(j), 34.0)
		k.modulate.a = 1.0 if assez else 0.6
	var mal_armes: bool = au_camp > 0 and diplo.force_au_camp() < au_camp * 0.8
	_ecrire_ici(boite, str(arg.get("dit", v["mal_armes"] if mal_armes else (str(t["connus"]) % diplo.guerriers(x)) if guerre.connu(x) else t["inconnus"])))
	par = _chemin(boite, vers, par, arg)
	var chemin: Control = boite.get_child(-1)
	chemin.visible = chemin.get_child_count() > 0
	# --- partir
	var pourquoi: String = diplo.refus(cle, id)
	var porteur: Node = diplo.caravanes.porteurs[par]
	if pourquoi == "":
		pourquoi = porteur.refus(vers)
	if pourquoi == "" and n > porteur.troupe_max():
		pourquoi = str(Marine.conf()["refus"]["troupe"]) % porteur.troupe_max()
	var pied := _rangee(boite)
	_bouton(pied, str(v["retour_liste"]), 66, func(): _aller({"v": cle}))
	var ch: Array = guerre.chances(x, id, n, porteur.force_pour(n) + (float(amis) if avec else 0.0)) if n > 0 else [0.0, 0.0]
	var dit := "%d %%" % roundi(ch[0] * 100.0) if absf(ch[1] - ch[0]) < 0.02 else Langue.t("%d à %d %%") % [roundi(ch[0] * 100.0), roundi(ch[1] * 100.0)]
	if pourquoi == "":
		dit = str(t["resume"]) % roundi(guerre.duree(diplo.caravanes.duree(vers, par, {"soldats": n}), allure, jours, par)) + "\n" + str(t["chances"]) % dit
	else:
		dit = str(t["chances"]) % dit
	var milieu: float = (ch[0] + ch[1]) / 2.0
	var mots: Label = _petit(hud._ligne(pied, dit, "vegetation_5" if milieu > 0.6 else "sable_3" if milieu > 0.35 else "fruit_2", LARGEUR - 66 - 84 - 12))
	mots.name = "Resume"
	mots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("line_spacing", -4)
	var ok := _bouton(pied, str(t["partir"]), 84, func():
		if diplo.agir(cle, id, n, {"par": par, "allure": allure, "jours": jours, "allies": avec, "terre": vers}):
			Sons.interface("ouvrir")
			_aller({"v": cle}), pourquoi == "" and n >= mini_)
	ok.name = "Partir"
	if ok.disabled:
		hud.expliquer(ok, func(): return pourquoi if pourquoi != "" else str(Donnees.diplomatie["refus"]["soldats"]) % mini_)
	if moyens.size() > 1:
		chemin.visible = true
	_se_refaire(boite)


## Un camp sur le décor : son blason et le nombre de ses guerriers.
func _camp(image: Control, chemin: String, compte: String, x: float, y := 20.0) -> void:
	_image(image, chemin, 32.0).position = Vector2(x + 14.0, y)
	var n := _mot(image, compte)
	n.add_theme_font_size_override("font_size", 10)
	n.add_theme_color_override("font_outline_color", Donnees.couleur("nuit_1"))
	n.add_theme_constant_override("outline_size", 4)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.position = Vector2(x, y + 34.0)
	n.custom_minimum_size.x = 60


# ------------------------------------------------------------------ le siège
func assieger(boite: Control) -> void:
	var x: Dictionary = guerre.siege()
	if x.is_empty():
		_aller.call_deferred(null)
		return
	var cible: Dictionary = diplo.voisin(x["v"])
	var image := _enseigne(boite, cible, str(t["titre_siege"]) % cible["nom"], 56.0)
	_camp(image, "ui/voisins/blason_0.png", str(int(x["n"]) + int(x.get("allies", 0))), 4.0, 3.0)
	_camp(image, blason(cible), str(diplo.guerriers(cible)), LARGEUR - 6.0 - 64.0, 3.0)
	var jauges := _rangee(boite)
	var niveaux := {}
	for cote in [[["sac", "ui/campagne/sac.png"], ["moral", "ui/bataille/moral.png"]], [["faim", "ui/campagne/faim.png"], ["rempart", "ui/bataille/t_mur.png"]]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.custom_minimum_size.x = (LARGEUR - 6.0) / 2.0
		jauges.add_child(col)
		for g in cote:
			var l := _groupe(col, 0.0)
			l.alignment = BoxContainer.ALIGNMENT_BEGIN
			_image(l, petite(g[1]), 16.0)
			var m: Label = _petit(_mot(l, str(t[g[0]]) , "ciel_4"))
			m.custom_minimum_size.x = 60
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var j := Mesure.new()
			l.add_child(j)
			niveaux[g[0]] = j
	_ecrire_ici(boite, "")
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 4)
	grille.add_theme_constant_override("v_separation", 3)
	boite.add_child(grille)
	for o in Campagne.conf()["ordres_siege"]:
		var non := guerre.refus(str(o["id"]))
		_ordre(grille, o, x["siege"]["ordre"] == o["id"], non)
	var pied := _groupe(boite, LARGEUR)
	pied.add_theme_constant_override("separation", 8)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller({"v": x["v"]}))
	if cible["guerre"]:
		_bouton(pied, str(diplo.action("paix")["nom"]), 80, func(): _aller({"v": x["v"], "page": "paix"})).name = "Paix"
	if guerre.theatre.possible():
		_bouton(pied, str(t["rejoindre"]), 120, func(): hud.commandement.ouvrir()).name = "Rejoindre"
	var relire := func():
		var ici: Dictionary = guerre.siege()
		if ici.is_empty():                              # l'assaut commence, ou ils se rendent
			if diplo.batailles().any(func(q): return q["cle"] == "campagne"):
				hud._ouvrir("bataille", {"cle": "campagne"})
			else:
				_aller(null)
			return
		var s: Dictionary = ici["siege"]
		var reste := float(ici["sac"]) / maxf(1.0, float(ici["n"]))
		niveaux["sac"].u = clampf(reste / 2.0, 0.0, 1.0)
		niveaux["moral"].u = diplo.armee.moral() / 100.0
		niveaux["faim"].u = 1.0 - float(s["faim"])
		niveaux["rempart"].u = float(s["mur"])
		_dire(str(t["attend"]) % ceili(float(s["attente"])) if s["ordre"] == "" else str(t["affames"]) if reste <= 0.0 and not Etat.creatif else str(t["assiege"]))
	relire.call()
	var horloge := Timer.new()
	horloge.wait_time = 0.5
	horloge.autostart = true
	boite.add_child(horloge)
	horloge.timeout.connect(relire)
	_se_refaire(boite)


func _ordre(grille: Control, o: Dictionary, la: bool, non: String) -> void:
	var b := Button.new()
	b.name = "Ordre_" + str(o["id"])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2((LARGEUR - 4.0) / 2.0, 34)
	if la:
		b.add_theme_stylebox_override("normal", hud._theme.get_stylebox("pressed", "Button"))
	grille.add_child(b)
	_contenu(b, str(o["icone"]), str(o["nom"]), non if non != "" else str(o["aide"]), 100.0)
	if non != "":
		b.get_child(0).modulate.a = 0.7
	b.pressed.connect(func():
		if diplo.diriger("siege", "", str(o["id"])):
			Sons.interface("ouvrir"))


func _contenu(b: Button, icone_: String, nom: String, aide: String, large: float) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 5
	l.offset_right = -5
	l.add_theme_constant_override("separation", 5)
	b.add_child(l)
	_pose(l, icone_, 24.0)
	var mots := VBoxContainer.new()
	mots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mots.add_theme_constant_override("separation", -2)
	l.add_child(mots)
	var haut: Label = hud._ligne(mots, nom, "ciel_4", large)
	haut.autowrap_mode = TextServer.AUTOWRAP_OFF
	haut.add_theme_font_size_override("font_size", 9)
	var bas: Label = hud._ligne(mots, aide, "ciel_3", large)
	bas.add_theme_font_size_override("font_size", 7)
	bas.add_theme_constant_override("line_spacing", -4)
	_laisser_passer(l)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ------------------------------------------------------------------ la paix
func negocier(boite: Control, arg: Dictionary) -> void:
	var cle := str(arg["v"])
	var x: Dictionary = diplo.voisin(cle)
	var choisi := str(arg.get("terme", "blanche"))
	hud._titre(boite, str(t["titre_paix"]) % x["nom"])
	var defile := Defile.new()
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 3)
	defile.add_child(liste)
	boite.add_child(defile)
	var termes: Array = Campagne.conf()["paix"]["termes"].filter(func(d): return d["id"] != "terre" or not diplo.terres.de(cle).is_empty())
	for d in termes:
		var b := Button.new()
		b.name = "Terme_" + str(d["id"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(LARGEUR, 34)
		if d["id"] == choisi:
			b.add_theme_stylebox_override("normal", hud._theme.get_stylebox("pressed", "Button"))
		liste.add_child(b)
		var aide := str(d["aide"])
		var l := _contenu(b, str(d["icone"]), str(d["nom"]), aide % Campagne.rations_de(x, d) if "%d" in aide else aide, 180.0)
		var a := Campagne.avis(guerre.accord(x, cle, str(d["id"])))
		var mot: Label = _petit(_mot(l, str(a["nom"]), str(a["couleur"])))
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.pressed.connect(func(): _aller(arg.merged({"terme": d["id"]}, true)))
	defile.custom_minimum_size = Vector2(LARGEUR + 8.0, minf(termes.size() * 37.0, hud._taille_ecran().y - 104.0))
	var pied := _groupe(boite, LARGEUR)
	pied.add_theme_constant_override("separation", 8)
	_bouton(pied, str(v["retour_liste"]), 80, func(): _aller({"v": cle}))
	var non: String = diplo.refus(cle, "paix")
	if non == "":
		non = guerre.refus_de_paix(x, choisi)
	var ok := _bouton(pied, str(t["envoyer"]), 100, func():
		if diplo.agir(cle, "paix", 0, {"terme": choisi}):
			Sons.interface("ouvrir")
			_aller({"v": cle}), non == "")
	ok.name = "Envoyer"
	if ok.disabled:
		hud.expliquer(ok, func(): return non)
	_se_refaire(boite)


## Une jauge qui suit le temps : pleine et verte, puis basse et rouge.
class Mesure extends Control:
	var u := 1.0:
		set(x):
			u = x
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(62, 7)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, custom_minimum_size.x, 7), Donnees.couleur("nuit_1"))
		draw_rect(Rect2(1, 1, (custom_minimum_size.x - 2.0) * u, 5), Donnees.couleur("vegetation_4" if u > 0.5 else "bronze_5" if u > 0.28 else "fruit_2"))
