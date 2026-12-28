extends Control
## Commander ses troupes sur la carte (Axel, 25/12 : « le même style de jeu pour mes batailles que Age of Empires »).
## Souris : encadrer ses hommes, clic droit pour les envoyer ou désigner un ennemi. Doigt : toucher une troupe, puis
## l'endroit ou l'ennemi ; glisser promène la vue, « Encadrer » entoure des hommes. En bas : une case par sorte de
## troupe, les gestes et les formations. Les ordres passent par diplomatie.diriger ; réglages : data/combat.json
## « commande » et « textes ».

var hud: CanvasLayer = null
var partie: Node = null
var actif := false                       # on commande : la barre de la cité laisse la place à celle-ci
var _barre: PanelContainer = null
var _rangee: HBoxContainer = null
var _tete: PanelContainer = null
var _compte: Label = null
var _aide: Label = null
var _sortes: Dictionary = {}             # sorte -> bouton
var _formes: Dictionary = {}
var _cadre_btn: Button = null
var _cadrer := false                     # le prochain glissé encadre (au doigt)
var _tenu := false
var _doigt := false                      # le geste vient d'un doigt
var _milieu := false                     # le bouton du milieu promène la vue
var _de := Vector2.ZERO
var _ici := Vector2.ZERO
var _glisse := false
var _dernier_ms := -9999
var _dernier_type := ""
var _signature := ""
var _annonce := ""
var _annonce_fin := -1.0
var _pouvoirs: Dictionary = {}           # ce que notre chef peut ordonner -> bouton
var _sols: HBoxContainer = null          # combien des nôtres sont dans les bois, sur une butte, dans l'eau
var _du_chef: PanelContainer = null      # le chef de guerre et ce qu'il peut ordonner, à gauche au-dessus de la barre
var _loin: PanelContainer = null         # chez l'ennemi : le campement, le siège, la retraite
var _boutons_loin: Dictionary = {}
var _jauges: Dictionary = {}
var _poser := false                      # le prochain toucher dit où camper
var _dresser := false                    # le prochain toucher dit contre quel mur dresser une échelle
var _k := 0                              # la bataille qu'on commande


func configurer(h: CanvasLayer) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_barre = PanelContainer.new()
	add_child(_barre)
	_barre.resized.connect(func(): hud._cuire_panneau(_barre); _placer())
	_rangee = HBoxContainer.new()
	_rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	_rangee.add_theme_constant_override("separation", 2)
	_barre.add_child(_rangee)
	_tete = PanelContainer.new()
	_tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tete.add_theme_stylebox_override("panel", hud._etiquette.get_theme_stylebox("panel"))
	add_child(_tete)
	var mots := VBoxContainer.new()
	mots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mots.add_theme_constant_override("separation", -2)
	_tete.add_child(mots)
	var l := HBoxContainer.new()
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.add_theme_constant_override("separation", 5)
	mots.add_child(l)
	_ecu(l, 0)
	_compte = _mot(l, 11, "ciel_4")
	_ecu(l, 1)
	_aide = _mot(mots, 8, "sable_3")
	_sols = HBoxContainer.new()
	_sols.alignment = BoxContainer.ALIGNMENT_CENTER
	_sols.add_theme_constant_override("separation", 3)
	_sols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mots.add_child(_sols)
	for id in ["tertre", "bois", "gue"]:
		var c: Dictionary = Donnees.combat["terrain"][id]
		var im := TextureRect.new()
		im.texture = Donnees.texture(str(c["icone"]))
		im.tooltip_text = str(c["nom"])
		im.set_meta("sol", id)
		_sols.add_child(im)
		_mot(_sols, 8, "ciel_4")
	_du_chef = PanelContainer.new()
	add_child(_du_chef)
	_du_chef.resized.connect(func(): hud._cuire_panneau(_du_chef); _placer())
	_loin = PanelContainer.new()
	add_child(_loin)
	_loin.resized.connect(func(): hud._cuire_panneau(_loin); _placer())


static func conf() -> Dictionary:
	return Donnees.combat["commande"]


func _mot(parent: Control, taille: int, couleur: String) -> Label:
	var m := Label.new()
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add_theme_font_size_override("font_size", taille)
	m.add_theme_color_override("font_color", Donnees.couleur(couleur))
	parent.add_child(m)
	return m


func _ecu(l: Control, camp: int) -> void:
	var t := TextureRect.new()
	t.name = "Ecu%d" % camp
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(14, 14)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(t)


func _champ() -> Node2D:
	partie = hud.partie
	if partie == null or partie.monde == null or partie.monde.get("cite") == null or not partie.monde.cite.existe():
		return null
	return partie.monde.cite.diplomatie.troupe.bataille


func _diplo() -> Node:
	return partie.monde.cite.diplomatie


## Prendre le commandement : la vue d'en haut, posée sur les nôtres.
func ouvrir() -> void:
	var champ := _champ()
	if champ == null:
		return
	hud.fermer_panneau()
	partie.ouvrir_vue_haute()
	if not partie.vue_haute:
		return
	hud.vue_cite.choisir("")
	partie.terre_vue = ""
	hud.vue_cite.changer_de_lieu()
	if not _diplo().cite.perils.actif().has("dx"):
		_diplo().guerre.theatre.rejoindre()
	var a: Dictionary = champ.attaque()
	if a.is_empty():
		return
	actif = true
	_k = int(a["k"])
	_annonce_fin = -1.0
	_signature = ""
	_poser = false
	_dresser = false
	var la := Vector2(float(a["x"]), float(a["y"]))
	if a.get("loin", false):
		la = la.lerp(Vector2(float(a["vx"]), float(a["vy"])), 0.3)
	partie.deplacer_regard(la - partie.monde.regard, true)
	if a.get("loin", false):
		partie.monde.suivre(partie.monde.regard, true)
	partie.zoom_libre(float(conf()["zoom"]) * (1.4 if hud._barre_tactile else 1.0))


## Ce qui se passe et qu'il faut savoir : dans l'en-tête si l'on commande, sinon à l'endroit même.
func annoncer(texte: String, p: Vector2) -> void:
	if not actif:
		hud.phrase_au_point(texte, p)
		return
	_annonce = texte
	_annonce_fin = float(_champ().combat.b["t"]) + float(conf()["annonce_s"])


func quitter() -> void:
	actif = false
	_lacher()
	if partie != null and partie.vue_haute and _k >= Theatre.NUMERO:      # du village ennemi, on revient chez soi
		partie.monde.regard = partie.monde.cite.milieu()
		partie.deplacer_regard(Vector2.ZERO, true)
		partie.monde.suivre(partie.monde.regard, true)
		var x: Dictionary = _diplo().gloire.en_attente()
		if not x.is_empty():                       # la ville est prise : que ramène-t-on ?
			hud._ouvrir.call_deferred("voisins", {"v": x["v"], "page": "victoire"})
	_k = 0


## Chez l'ennemi : jusqu'où la vue peut aller, [centre, rayon], ou rien (scripts/partie_carte.gd, deplacer_regard).
func portee() -> Array:
	var a: Dictionary = _champ().attaque() if actif and _champ() != null else {}
	return [Vector2(float(a["vx"]), float(a["vy"])).lerp(Vector2(float(a["x"]), float(a["y"])), 0.5), float(Donnees.combat["loin"]["regard_u"])] if a.get("loin", false) else []


func _process(_delta: float) -> void:
	if not actif:
		if visible:
			visible = false
		return
	var champ := _champ()
	if champ == null or not partie.vue_haute or champ.attaque().is_empty() or int(champ.attaque()["k"]) != _k:
		quitter()
		return
	visible = hud._panneau == null
	if not visible:
		return
	if champ.combat != null and Engine.get_process_frames() % 6 == 0:
		_remplir(champ)
	_au_bord(_delta)
	queue_redraw()


# ------------------------------------------------------------------ la barre
func _bouton(icone: String, texte: String, aide: String, action: Callable, bascule := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = bascule
	b.icon = Donnees.texture(icone)
	b.text = texte
	b.tooltip_text = aide
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 7)
	var grand: bool = hud._barre_tactile
	b.add_theme_constant_override("icon_max_width", 22 if grand else 16)
	b.custom_minimum_size = Vector2(hud.au_doigt(33.0), hud.au_doigt(29.0))
	for etat in ["normal", "hover", "pressed", "hover_pressed"]:
		var f: StyleBox = hud._theme.get_stylebox("pressed" if etat == "hover_pressed" else etat, "Button").duplicate()
		f.set_content_margin_all(2)
		b.add_theme_stylebox_override(etat, f)
	b.pressed.connect(action)
	_rangee.add_child(b)
	return b


## Une case par sorte de troupe : combien ils sont ; la toucher les choisit tous.
func _remplir(champ: Node2D) -> void:
	var nous := {}
	var tous := 0.0
	var eux := 0.0
	var caches := 0.0
	for h in champ.combat.b["hommes"]:
		if h["fuit"]:
			continue
		if int(h["c"]) == 0:
			nous[h["ty"]] = float(nous.get(h["ty"], 0.0)) + (1.0 if Combat.engin(h) or h["ty"] == "chef" else float(h["p"]))
			tous += float(h["p"])
		else:
			eux += float(h["p"])
			caches += 0.0 if champ.combat.visible(h) else float(h["p"])
	var sig := str(nous.keys()) + str(hud._barre_tactile) + str(hud._theme.get_instance_id())
	if sig != _signature:
		_signature = sig
		_batir(nous.keys())
	for ty in _sortes:
		_sortes[ty].text = str(roundi(nous.get(ty, 0.0))) if ty != "chef" else _diplo().chef.nom()
		_sortes[ty].set_pressed_no_signal(_tous_choisis(champ, ty))
	for f in _formes:
		_formes[f].set_pressed_no_signal(str(champ.combat.b["forme"]) == f)
	_dire_les_sols(champ)
	for id in _pouvoirs:
		var attend: float = champ.combat.attente(0, id)
		_pouvoirs[id].disabled = attend > 0.0 or champ.combat.b["issue"] != "" or champ.combat.a_couvert()
		_pouvoirs[id].text = "%d s" % ceili(attend) if attend > 0.0 else str(Combat.pouvoir_de(id)["court"])
	if _cadre_btn != null:
		_cadre_btn.set_pressed_no_signal(_cadrer)
	var a: Dictionary = champ.attaque()
	var t: Dictionary = Donnees.combat["textes"]
	var loin: bool = a.get("loin", false)
	var venus: bool = champ.combat.b["venus"]
	_compte.text = "%d  /  %s" % [roundi(tous), str(roundi(eux if venus else float(a["n"])))]
	if venus and caches > 0.0 and champ.embrume():            # on ne compte que ceux qu'on voit ; le reste est dans le journal
		_compte.text = "%d  /  %s" % [roundi(tous), str(t["eux_vus"]) % roundi(eux - caches) if roundi(eux - caches) > 0 else str(t["eux_caches"])]
	var choisis: int = champ.choisis.size()
	var reste := 0.0 if loin else float(_diplo().cite.perils.decl("attaque")["annonce_s"]) - float(a["t"])
	var nouvelle: bool = float(champ.combat.b["t"]) < _annonce_fin and a.get("texte", "") == ""
	_aide.add_theme_color_override("font_color", Donnees.couleur("peau_5" if nouvelle else "sable_3"))
	_aide.text = _annonce if nouvelle else str(a["texte"]) if a.get("texte", "") != "" else str(t["avant"]) % ceili(reste) if choisis == 0 and not champ.au_contact() and reste > 0.0 \
			else str(t["aide_doigt" if hud._barre_tactile else "aide_souris"]) if choisis == 0 or not champ.combat.b["commande"] else str(t["choisi"]) if choisis == 1 else str(t["choisis"]) % choisis
	var q: Dictionary = champ.combat.ouvrage(champ.ouvrages.vise) if champ.ouvrages.vise != "" else {}
	if not q.is_empty() and not nouvelle:                 # la vie de ce qu'on attaque, en chiffres
		_aide.text = str(t["pv"]) % [q["nom"], ceili(champ.combat.pv(champ.ouvrages.vise) * float(q["max"])), int(q["max"])]
	if loin:
		_remplir_loin(champ, a)
		if not nouvelle and a.get("texte", "") == "" and (choisis == 0 or _poser or _dresser or Theatre.petite(_diplo().campagne())):
			_aide.text = str(t[_conseil(champ, a)])
	_aide.text = _a_la_ligne(_aide.text)
	_tete.find_child("Ecu0", true, false).texture = Donnees.texture("ui/voisins/blason_0.png")
	_tete.find_child("Ecu1", true, false).texture = Donnees.texture("ui/voisins/blason_%d.png" % int(_diplo().voisin(a["v"]).get("blason", 1)))
	_placer()


## Un long message (l'issue d'une bataille) passe à la ligne au lieu de sortir de l'écran.
func _a_la_ligne(texte: String) -> String:
	var large := maxf(hud.place_en_haut().size.x - 16.0, 160.0)
	var police := _aide.get_theme_font("font")
	var taille := _aide.get_theme_font_size("font_size")
	var lignes: Array[String] = [""]
	for mot in Langue.morceaux(texte.replace(" × ", "\u00a0×\u00a0")):
		var essai := lignes[-1] + mot
		if lignes[-1] != "" and police.get_string_size(essai.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > large:
			lignes.append(mot)
		else:
			lignes[-1] = essai
	return "\n".join(lignes.map(func(l): return l.strip_edges()))


func _dire_les_sols(champ: Node2D) -> void:
	var n := {}
	for h in champ.combat.camp(0):
		if not Combat.engin(h):
			var ou := str(champ.combat.vif(int(h["i"]))["terrain"])
			n[ou] = int(n.get(ou, 0)) + 1
	var l := _sols.get_children()
	for i in range(0, l.size(), 2):
		var k := int(n.get(l[i].get_meta("sol"), 0))
		l[i].visible = k > 0
		l[i + 1].visible = k > 0
		l[i + 1].text = str(k)
	_sols.visible = n.keys().any(func(x): return x != "")


func _batir(sortes: Array) -> void:
	for x in _rangee.get_children():
		_rangee.remove_child(x)
		x.queue_free()
	_sortes.clear()
	_formes.clear()
	_pouvoirs.clear()
	_cadre_btn = null
	_habiller(_barre)
	for ty in ["belier", "catapulte", "trebuchet", "bombarde", "lance", "epee", "arc", "cavalier", "char", "allie", "peuple"]:
		if ty in sortes:
			var d: Dictionary = Bataille.type(ty) if not Combat.type(ty).get("engin", false) else Combat.type(ty)
			_sortes[ty] = _bouton(str(d["icone"]), "", "%s. %s" % [d["nom"], d["aide"]], func(): choisir_sorte(ty), true)
	_espace()
	for x in conf()["actions"]:
		if x.get("tactile", false) and not hud._barre_tactile:
			continue
		var b := _bouton(str(x["icone"]), str(x["nom"]), str(x["aide"]), func(): _geste(str(x["id"])), x["id"] == "cadre")
		if x["id"] == "cadre":
			_cadre_btn = b
	_espace()
	for f in Bataille.conf()["formations"]:
		_formes[f["id"]] = _bouton(str(f["icone"]), "", "%s. %s" % [f["nom"], f["aide"]], func(): _former(str(f["id"])), true)
	_espace()
	_bouton(str(Donnees.cite["vue"]["icone_retour"]), str(Donnees.combat["textes"]["retour"]), str(Donnees.combat["textes"]["aide_retour"]), quitter)
	_barre.reset_size()
	_batir_chef("chef" in sortes)
	_batir_loin()


func _habiller(p: PanelContainer) -> void:
	p.remove_theme_stylebox_override("panel")
	var s: StyleBox = p.get_theme_stylebox("panel").duplicate()
	s.set_content_margin_all(float(Donnees.cite["vue"]["marge_barre"]))
	p.set_meta("style_source", s)
	hud._cuire_panneau(p)


## Le chef de guerre, et à côté de lui ses ordres.
func _batir_chef(la: bool) -> void:
	for x in _du_chef.get_children():
		_du_chef.remove_child(x)
		x.queue_free()
	_du_chef.visible = la
	if not la:
		return
	_habiller(_du_chef)
	var garde := _rangee
	_rangee = HBoxContainer.new()
	_rangee.add_theme_constant_override("separation", 2)
	_du_chef.add_child(_rangee)
	var d := Combat.type("chef")
	_sortes["chef"] = _bouton(str(d["icone"]), "", "%s. %s" % [d["nom"], d["aide"]], func(): choisir_sorte("chef"), true)
	for p in Donnees.combat["chef"]["pouvoirs"]:
		var id := str(p["id"])
		_pouvoirs[id] = _bouton(str(p["icone"]), str(p["court"]), "%s. %s" % [p["nom"], p["aide"]], func(): _pouvoir(id))
		_pouvoirs[id].name = "Chef_" + id
	_rangee = garde
	_du_chef.reset_size()


## Chez l'ennemi, à droite au-dessus de la barre : où en est le siège, et ce qui ne se donne qu'à toute l'armée.
func _batir_loin() -> void:
	for x in _loin.get_children():
		_loin.remove_child(x)
		x.queue_free()
	_boutons_loin.clear()
	_jauges.clear()
	var a: Dictionary = _champ().attaque()
	_loin.visible = a.get("loin", false)
	if not _loin.visible:
		return
	_habiller(_loin)
	var petite: bool = Theatre.petite(_diplo().campagne())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_loin.add_child(col)
	if petite:
		var l := _jauge("repere", "ui/campagne/guet_petit.png", col)
		l.alignment = BoxContainer.ALIGNMENT_CENTER
		_jauges["repere"].custom_minimum_size.x = 80
	else:
		var jauges := GridContainer.new()          # les nôtres, puis les leurs
		jauges.columns = 4
		jauges.add_theme_constant_override("h_separation", 5)
		jauges.add_theme_constant_override("v_separation", 0)
		col.add_child(jauges)
		for g in [["sac", "ui/campagne/sac_petit.png"], ["moral", "ui/bataille/moral_petit.png"], ["faim", "ui/campagne/faim_petit.png"], ["rempart", "ui/bataille/t_mur_petit.png"]]:
			if g[0] == "rempart" and not _diplo().voisin(a["v"]).get("mur", false):
				continue
			_jauge(g[0], g[1], jauges)
	var garde := _rangee
	_rangee = HBoxContainer.new()
	_rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	_rangee.add_theme_constant_override("separation", 2)
	col.add_child(_rangee)
	for x in conf()["loin"]:
		if x.get("siege" if petite else "raid", false) or x["id"] in Theatre.ENGINS and not x["id"] in _champ().combat.b["engins"]:
			continue
		_boutons_loin[x["id"]] = _bouton(str(x["icone"]), str(x["nom"]), str(x["aide"]), func(): _geste_loin(str(x["id"])), x["id"] in ["camp", "discret", "echelles"])
		_boutons_loin[x["id"]].name = "Loin_" + str(x["id"])
	_rangee = garde
	_loin.reset_size()


func _jauge(id: String, icone: String, parent: Control) -> HBoxContainer:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 3)
	l.tooltip_text = str(Donnees.combat["textes"][id])
	parent.add_child(l)
	var i := TextureRect.new()
	i.texture = Donnees.texture(icone)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.custom_minimum_size = Vector2(16, 16)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(i)
	_jauges[id] = FenetreCampagne.Mesure.new()
	_jauges[id].custom_minimum_size.x = 34
	l.add_child(_jauges[id])
	return l


func _remplir_loin(champ: Node2D, a: Dictionary) -> void:
	var x: Dictionary = _diplo().campagne()
	if _boutons_loin.has("camp"):
		_boutons_loin["camp"].set_pressed_no_signal(_poser)
	if _boutons_loin.has("discret"):
		_boutons_loin["discret"].set_pressed_no_signal(champ.combat.b["discret"])
		_boutons_loin["discret"].disabled = not champ.combat.a_couvert()
		_jauges["repere"].u = float(champ.combat.b["repere"])
	var campe: bool = champ.combat.campe()          # on campe d'abord ; ensuite seulement on construit
	if _boutons_loin.has("camp") and _boutons_loin["camp"].visible == campe:
		_boutons_loin["camp"].visible = not campe
		_loin.reset_size.call_deferred()
	for id in Theatre.ENGINS:
		if not _boutons_loin.has(id):
			continue
		_boutons_loin[id].visible = campe
		var k: Dictionary = champ.combat.b["chantier"]
		var pret: int = int(champ.combat.b["stock"]) if id == "echelles" else 0
		_boutons_loin[id].disabled = pret == 0 and not champ.combat.constructible(id)
		_boutons_loin[id].text = "%d %%" % int(float(k["u"]) * 100.0) if not k.is_empty() and k.get("quoi", "belier") == id else "× %d" % pret if pret > 0 else str(conf()["loin"].filter(func(q): return q["id"] == id)[0]["nom"])
	if _boutons_loin.has("echelles"):
		_boutons_loin["echelles"].set_pressed_no_signal(_dresser)
	if _boutons_loin.has("feu"):
		_boutons_loin["feu"].disabled = champ.combat.a_portee_de_torche(_ids(champ)).is_empty()
	if not _jauges.has("sac") or not x.has("siege"):
		return
	_jauges["sac"].u = clampf(float(x["sac"]) / maxf(1.0, float(x["n"])) / 2.0, 0.0, 1.0)
	var m := 0.0
	var gens: Array = champ.combat.camp(0)
	for h in gens:
		m += float(h["m"]) / gens.size()
	_jauges["moral"].u = m / 100.0
	_jauges["faim"].u = 1.0 - float(x["siege"]["faim"])
	if _jauges.has("rempart"):
		_jauges["rempart"].u = float(x["siege"]["mur"])


## Ce qu'il faudrait faire maintenant.
func _conseil(champ: Node2D, a: Dictionary) -> String:
	if _poser:
		return "aide_camp"
	if _dresser:
		return "aide_echelle"
	if champ.combat.b.get("leve", false):
		return "aide_leve"
	if Theatre.petite(_diplo().campagne()):
		return "aide_vus" if not champ.combat.a_couvert() else "aide_noir" if not champ.combat.brulables().any(func(q): return champ.connu(q["p"])) else "aide_feu" if not champ.combat.a_portee_de_torche(_ids(champ)).is_empty() else "aide_petite"
	if champ.diplo.campagne().has("terre"):          # une borne n'a pas de rempart à assiéger
		return "aide_borne"
	if champ.combat.campe() and champ.sol.gue_ouvert != Vector2.INF and not champ.combat.au_contact():
		return "aide_gue"
	return "aide_belier" if champ.combat.campe() and champ.combat.beliers() == 0 and int(champ.combat.b["stock"]) == 0 and champ.combat.b["echelles"].is_empty() and champ.combat.b["chantier"].is_empty() else "aide_siege" if champ.combat.campe() else "aide_sans_camp" if champ.combat.b["camp"].is_empty() else "aide_doigt" if hud._barre_tactile else "aide_souris"


func _geste_loin(id: String) -> void:
	if id == "camp":
		_poser = not _poser
		_dresser = false
		return
	if id == "journal":
		hud._ouvrir("voisins", {"v": str(_champ().attaque()["v"]), "page": "journal"})
		return
	var champ := _champ()
	if id in ["discret", "feu"] or id in Theatre.ENGINS:
		if champ == null or champ.combat == null:
			return
		if id == "echelles" and int(champ.combat.b["stock"]) > 0:      # il y en a : où la dresser ?
			_dresser = not _dresser
			_poser = false
			return
		if id == "feu" and champ.combat.a_portee_de_torche(_ids(champ)).is_empty():
			annoncer(str(Donnees.combat["textes"]["trop_loin_feu"]), partie.monde.regard)
		elif _diplo().diriger("cite", ",".join(_ids(champ).map(func(i): return str(i))), id):
			Sons.interface("ouvrir")
		return
	if id == "sommer" and _diplo().guerre.refus("sommer") != "":
		annoncer(_diplo().guerre.refus("sommer"), partie.monde.regard)
	elif _diplo().diriger("siege", "", id):
		Sons.interface("ouvrir")


func _espace() -> void:
	var c := Control.new()
	c.custom_minimum_size.x = 4
	_rangee.add_child(c)


func _placer() -> void:
	var e: Vector2 = hud._taille_ecran()
	_barre.position = Vector2((e.x - _barre.size.x) / 2.0, e.y - _barre.size.y - 2.0).round()
	_du_chef.position = Vector2(4.0, _barre.position.y - _du_chef.size.y - 3.0).round()
	_loin.position = Vector2(e.x - _loin.size.x - 4.0, _barre.position.y - _loin.size.y - 3.0).round()
	_tete.reset_size()
	var haut: Rect2 = hud.place_en_haut()
	var x := clampf((e.x - _tete.size.x) / 2.0, haut.position.x, maxf(haut.position.x, haut.end.x - _tete.size.x))
	_tete.position = Vector2(x, 3.0 if _tete.size.x <= haut.size.x else haut.end.y + 3.0).round()


# ------------------------------------------------------------------ choisir
## Ceux à qui l'on parle : les hommes choisis, sinon tous.
func _ids(champ: Node2D) -> Array:
	return champ.choisis.keys() if not champ.choisis.is_empty() else _miens(champ).map(func(h): return int(h["i"]))


func _miens(champ: Node2D) -> Array:
	return champ.combat.b["hommes"].filter(func(h): return int(h["c"]) == 0 and not h["fuit"])


func _tous_choisis(champ: Node2D, ty: String) -> bool:
	var la := _miens(champ).filter(func(h): return h["ty"] == ty)
	return not la.is_empty() and la.all(func(h): return champ.choisis.has(int(h["i"])))


## Toute une sorte. Une deuxième fois : on l'enlève du choix. Deux touchers vite : elle seule.
func choisir_sorte(ty: String) -> void:
	var champ := _champ()
	if champ == null or champ.combat == null:
		return
	var tous := _tous_choisis(champ, ty)
	var vite := Time.get_ticks_msec() - _dernier_ms < int(conf()["double_ms"]) and _dernier_type == ty
	_dernier_ms = Time.get_ticks_msec()
	_dernier_type = ty
	if vite:
		champ.choisis.clear()
		tous = false
	for h in _miens(champ):
		if h["ty"] == ty:
			if tous:
				champ.choisis.erase(int(h["i"]))
			else:
				champ.choisis[int(h["i"])] = true
	_remplir(champ)


## Ceux de la même sorte qui se tiennent ensemble, de proche en proche.
func _troupe_de(champ: Node2D, h: Dictionary) -> Array:
	var reste := _miens(champ).filter(func(x): return x["ty"] == h["ty"])
	var res := [h]
	reste.erase(h)
	var i := 0
	while i < res.size():
		for x in reste.duplicate():
			if Combat.lieu(x).distance_to(Combat.lieu(res[i])) < float(Donnees.combat["ralliement_u"]):
				res.append(x)
				reste.erase(x)
		i += 1
	return res


## L'homme touché en p : le plus près, les nôtres ou les leurs.
func _homme_sous(champ: Node2D, p: Vector2, camp: int) -> Dictionary:
	var r := float(conf()["prise_doigt_u" if _doigt else "prise_u"])
	var mieux := {}
	for h in champ.combat.b["hommes"]:
		if int(h["c"]) != camp or h["fuit"] or camp == 1 and champ.embrume() and not champ.combat.visible(h):
			continue
		var d := (Combat.lieu(h) + Vector2(0, -12.0 - champ.sol.hauteur(Combat.lieu(h)) * float(Donnees.combat["terrain"]["tertre"]["haut_u"]))).distance_to(p)
		if d < r:
			r = d
			mieux = h
	return mieux


# ------------------------------------------------------------------ ordonner
func _donner(quoi: String) -> bool:
	var champ := _champ()
	if champ == null or not champ.en_cours() or champ.choisis.is_empty():
		return false
	return _diplo().diriger("cite", ",".join(champ.choisis.keys().map(func(i): return str(i))), quoi)


func _geste(id: String) -> void:
	var champ := _champ()
	if champ == null or champ.combat == null:
		return
	if id == "cadre":
		_cadrer = not _cadrer
		return
	if champ.choisis.is_empty():                 # personne de choisi : tout le monde
		for h in _miens(champ):
			champ.choisis[int(h["i"])] = true
	if _donner(id):
		Sons.interface("ouvrir")


func _pouvoir(id: String) -> void:
	var champ := _champ()
	var x: Dictionary = champ.combat.chef(0) if champ != null and champ.combat != null else {}
	if not x.is_empty() and _diplo().diriger("cite", str(int(x["i"])), "chef:" + id):
		_remplir(champ)


func _former(f: String) -> void:
	var champ := _champ()
	if champ == null or champ.combat == null:
		return
	if champ.choisis.is_empty():
		for h in _miens(champ):
			champ.choisis[int(h["i"])] = true
	_donner("f:" + f)
	_remplir(champ)


## Aller en p, ou attaquer l'ennemi qui s'y tient.
func envoyer(p: Vector2) -> void:
	var champ := _champ()
	if champ == null or champ.combat == null:
		return
	if _poser:
		_poser = false
		if champ.en_cours() and _diplo().diriger("cite", ",".join(_miens(champ).map(func(h): return str(int(h["i"])))) , "camp:%.1f:%.1f" % [p.x, p.y]):
			champ.marquer(p, false)
		return
	if _dresser:
		_dresser = false
		var mur: String = champ.ouvrage_sous(p, true)
		if champ.combat.appui_pres_de(mur).is_empty():
			annoncer(str(Donnees.combat["textes"]["echelle_ou"]), p)
		elif champ.en_cours() and _diplo().diriger("cite", ",".join(_ids(champ).map(func(i): return str(i))), "dresser:" + mur):
			champ.marquer(champ.combat.ouvrage(mur)["p"], true)
			Sons.interface("ouvrir")
		return
	if champ.choisis.is_empty():
		if not Theatre.petite(_diplo().campagne()):
			return
		for i in _ids(champ):                      # une poignée d'hommes : ils vont ensemble
			champ.choisis[i] = true
	var e := _homme_sous(champ, p, 1)
	var quoi: String = champ.ouvrage_sous(p, _doigt) if e.is_empty() or champ.sol.separes(Combat.lieu(e), champ.combat.abri(0)) else ""
	if quoi != "" and not champ.combat.a_couvert():
		if _donner("abattre:" + quoi):
			champ.ouvrages.vise = quoi
			champ.marquer(champ.combat.ouvrage(quoi)["p"], true)
		return
	champ.ouvrages.vise = ""
	if _donner("attaquer:%d" % int(e["i"]) if not e.is_empty() else "aller:%.1f:%.1f" % [p.x, p.y]):
		champ.marquer(Combat.lieu(e) if not e.is_empty() else p, not e.is_empty())


# ------------------------------------------------------------------ souris et doigt
## Appelée par hud._unhandled_input avant la barre de la cité ; vrai si l'évènement est pris.
func entree(event: InputEvent) -> bool:
	if not actif or not visible:
		return false
	if event is InputEventMouseButton:
		_doigt = event.device == InputEvent.DEVICE_ID_EMULATION
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_milieu = event.pressed
			_ici = event.position
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				envoyer(hud._point_du_monde(event.position))
			return true
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			_tenu = true
			_glisse = false
			_de = event.position
			_ici = event.position
		elif _tenu:
			_ici = event.position
			_relacher()
		return true
	if event is InputEventMouseMotion:
		if _milieu or _tenu:
			_bouger(event.position)
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("menu"):
		if _poser:
			_poser = false
		elif _champ().choisis.is_empty():
			quitter()
		else:
			_champ().choisis.clear()
		return true
	return false


func _bouger(ecran: Vector2) -> void:
	if not _milieu and not _glisse and ecran.distance_to(_de) > float(conf()["toucher_px"]) * get_global_transform_with_canvas().get_scale().y / 2.0:
		_glisse = true
	if _milieu or _glisse and _doigt and not _cadrer:
		partie.deplacer_regard((_ici - ecran) / partie.monde.get_canvas_transform().get_scale(), true)
	_ici = ecran


func _relacher() -> void:
	_tenu = false
	var champ := _champ()
	if champ == null or champ.combat == null:
		return
	if _glisse:
		_glisse = false
		if _doigt and not _cadrer:
			return
		_cadrer = false
		_encadrer(champ)
		return
	var p: Vector2 = hud._point_du_monde(_ici)
	if _poser:
		envoyer(p)
		return
	var h := _homme_sous(champ, p, 0)
	var e := _homme_sous(champ, p, 1)
	if not h.is_empty() and (e.is_empty() or not _doigt):
		var double: bool = Time.get_ticks_msec() - _dernier_ms < int(conf()["double_ms"]) and _dernier_type == str(h["ty"])
		if not Input.is_key_pressed(KEY_SHIFT):
			champ.choisis.clear()
		for x in _miens(champ).filter(func(y): return y["ty"] == h["ty"]) if double else _troupe_de(champ, h):
			champ.choisis[int(x["i"])] = true
		_dernier_ms = Time.get_ticks_msec()
		_dernier_type = str(h["ty"])
		Sons.interface("ouvrir")
	elif _doigt:
		envoyer(p)
	elif not Input.is_key_pressed(KEY_SHIFT):
		champ.choisis.clear()


func _encadrer(champ: Node2D) -> void:
	var r := Rect2(hud._point_du_monde(_de), Vector2.ZERO).expand(hud._point_du_monde(_ici))
	if not Input.is_key_pressed(KEY_SHIFT):
		champ.choisis.clear()
	for h in _miens(champ):
		if r.has_point(Combat.lieu(h) + Vector2(0, -8)):
			champ.choisis[int(h["i"])] = true


func _lacher() -> void:
	_tenu = false
	_glisse = false
	_milieu = false


## La souris au bord de l'écran fait défiler le champ.
func _au_bord(delta: float) -> void:
	if _doigt or hud._barre_tactile or not hud._souris or not get_window().has_focus():
		return
	var m := get_viewport().get_mouse_position()
	var e := get_viewport_rect().size
	if not Rect2(Vector2.ZERO, e).has_point(m):
		return
	var d := Vector2(float(m.x > e.x - 4.0) - float(m.x < 4.0), float(m.y > e.y - 4.0) - float(m.y < 4.0))
	if d != Vector2.ZERO:
		partie.deplacer_regard(d * 260.0 * delta / maxf(0.01, Engine.time_scale), true)


func _draw() -> void:
	if not (_tenu and _glisse and (not _doigt or _cadrer)):
		return
	var f := get_global_transform_with_canvas().affine_inverse()
	var r := Rect2(f * _de, Vector2.ZERO).expand(f * _ici)
	var c := Donnees.couleur("ciel_4")
	draw_rect(r, Color(c, 0.12))
	draw_rect(r.grow(1.0), Donnees.couleur("nuit_1"), false, 1.0)
	draw_rect(r, c, false, 1.0)
