extends SceneTree
## Défauts relevés par le critique (22/12), pour qu'ils ne reviennent pas :
##  - le guide ne dit plus « touche le sol » (on ne marche plus au clic) ;
##  - un arbre ne se nomme (et ne se touche) que sur son dessin, pas sur l'herbe de son cadre ;
##  - « Reste près du feu » seulement s'il y a un feu, un autre conseil sinon ;
##  - deux noms voisins de l'arbre des savoirs ne se touchent jamais, à aucun âge ;
##  - la carte du guide ne recouvre aucun bouton, même sur un écran étroit au doigt ;
##  - la sauvegarde demandée par le joueur se confirme à l'écran ;
##  - un arbre translucide laisse toucher l'eau et les objets qu'on voit à travers ;
##  - le lit de feuilles se pose à découvert, et le premier apprend son savoir sans point ;
##  - la réserve d'eau vide passe devant tout autre rappel du guide ;
##  - toucher un objet hors d'atteinte montre la phrase « Rapproche-toi », une seule à la fois.
## Usage : godot --headless --path . -s tests/test_critique.gd

var echecs := 0
var p: Node
var n := 0


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var e := root.get_node("Etat")
	e.FICHIER_SAUVEGARDE = "user://sauvegarde_test_critique.json"
	e.effacer_sauvegarde()
	e.regler_option("guide", true)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		p.nouvelle_partie(2)
	if n < 14:
		return false
	p.hud.fermer_panneau()
	_mots()
	_dessins()
	_nuit()
	_arbre()
	_ecran()
	_sauvegarde()
	_voile()
	_trop_loin()
	_refus()
	_refus_partout()
	_lit()
	_soif()
	_outil_neuf()
	_grotte_au_bouton()
	_bulle_et_guide()
	_nouvelle()
	_foyer()
	_fin()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs else 0)
	return true


## « Nouvelle » ne relance rien au premier toucher : elle demande, et renoncer ramène aux Réglages.
func _nouvelle() -> void:
	var e := root.get_node("Etat")
	var avant := [e.graine, e.temps_jeu, p.humain]
	p.hud._ouvrir("menu")
	for b in p.hud._panneau.find_children("*", "Button", true, false):
		if b.text == "Nouvelle":
			b.pressed.emit()
			break
	verifier(p.hud._panneau_nom == "nouvelle" and avant == [e.graine, e.temps_jeu, p.humain], "« Nouvelle » demande d'abord, la partie est intacte")
	p.hud._panneau.find_child("Garder", true, false).pressed.emit()
	verifier(p.hud._panneau_nom == "menu", "« Garder ma partie » ramène aux Réglages")
	p.hud.fermer_panneau()


## Passer derrière : un foyer garde toutes ses pierres, un four s'efface avec ses flammes.
func _foyer() -> void:
	for id in ["feu_camp", "feu_tribu", "four_potier"]:
		var o = p.monde.placer_objet(id, p.humain.position + Vector2(0, 14))
		o.surveiller_personnage()
		for i in 30:
			o._process(0.05)
		var a: float = o.sprite.modulate.a
		var flammes: Array = o._flammes.map(func(f): return f["vive"].modulate.a)
		verifier(not o._flammes.is_empty() and (a == 1.0 if o._devant else a < 0.7) and flammes.all(func(x): return is_equal_approx(x, a)),
			"derrière %s : d'un seul tenant (image %.2f, flammes %s)" % [id, a, flammes])
		p.monde.retirer_objet(o)


func _mots() -> void:
	var texte := JSON.stringify(root.get_node("Donnees").tutoriel)
	verifier(not "touche le sol" in texte, "le guide ne fait plus toucher le sol pour marcher")
	p.hud.guide._parle = 0.0
	p.hud.guide.rappeler_la_marche()
	verifier(p.hud.guide._parle > 0.0, "toucher le sol au début : le guide redit comment on marche")


func _dessins() -> void:
	var vides := 0
	var pleins := 0
	var faux := 0
	for o in p.monde.autour(p.humain.position, 400.0):
		if o.sprite == null or not o.visible or not o.est_interactif() or o._largeur < 60.0:
			continue
		var r: Rect2 = o.rect_clic()
		for i in 12:
			for j in 12:
				var q: Vector2 = r.position + r.size * Vector2((i + 0.5) / 12.0, (j + 0.5) / 12.0)
				if load("res://scripts/fabrique_sprites.gd").peint(o.sprite, q, 3.0):
					pleins += 1
				else:
					vides += 1
					if p.monde.objet_sous(q) == o:
						faux += 1
	verifier(pleins > 100 and vides > 100, "arbres examinés : %d points peints, %d vides" % [pleins, vides])
	verifier(faux == 0, "aucun arbre nommé là où il n'est pas dessiné (%d)" % faux)


func _nuit() -> void:
	var e := root.get_node("Etat")
	var g = p.hud.guide
	var jour: float = e._tribu()["duree_jour_s"]
	e.temps_jeu = 0.4 * jour
	g._suivre_rappels()
	verifier(g._rappel.is_empty(), "le jour, pas de conseil de nuit")
	e.temps_jeu = 0.8 * jour
	g._suivre_rappels()
	verifier(str(g._rappel.get("id", "")) == "nuit_sans_feu", "la nuit sans feu : %s" % g._rappel.get("id", "rien"))
	g._rappel = {}
	p.monde.placer_objet("feu_camp", p.humain.position + Vector2(30, 0))
	g._suivre_rappels()
	verifier(str(g._rappel.get("id", "")) == "nuit", "la nuit près d'un feu : %s" % g._rappel.get("id", "rien"))
	e.temps_jeu = 1.3 * jour
	g._suivre_rappels()
	verifier(g._rappel.is_empty(), "au matin, le conseil de nuit s'en va")


func _arbre() -> void:
	var t := root.get_node("Technologies")
	var d := root.get_node("Donnees")
	var avant: Dictionary = t.etats.duplicate(true)
	for tech in d.technologies:
		t.etats[tech["id"]] = {"etat": "maitrisee"}
	var arbre = load("res://scripts/arbre_savoirs.gd").new()
	arbre.construire()
	var rects := []
	var touchent := 0
	for id in arbre._pos:
		var l := 0.0
		for ligne in arbre._noms[id]:
			l = maxf(l, arbre.largeur(ligne))
		var p0: Vector2 = arbre._pos[id]
		# la bulle et son nom
		var r := Rect2(p0.x - maxf(l / 2, arbre.R), p0.y - arbre.R, maxf(l, 2 * arbre.R), arbre.R + arbre._dessous(id))
		if not arbre.limites.encloses(r):
			touchent += 1
		for autre in rects:
			if r.intersects(autre):
				touchent += 1
		rects.append(r)
	verifier(rects.size() == d.technologies.size() and touchent == 0,
		"arbre : %d savoirs, aucun ne se touche ni ne déborde (%d)" % [rects.size(), touchent])
	verifier(arbre.limites.size.y > 2.0 * arbre.limites.size.x, "l'arbre est tout en longueur : %s" % arbre.limites.size)
	arbre.free()
	t.etats = avant


func _ecran() -> void:
	var hud = p.hud
	hud._taille_barre(true)
	var c: float = hud._cote_barre()
	verifier(c >= 28.0, "au doigt, les icônes du haut font au moins 28 unités (%d)" % c)
	var n: int = hud._boutons.get_child_count()
	for l in [480.0, 600.0, 700.0]:
		var ecran := Vector2(l, 270)
		hud._boutons.position.x = l - 4 - n * (c + 1)
		var g = hud.guide
		var carte := Rect2(g._place_carte(ecran), g._carte.size)
		var barre := Rect2(hud._boutons.position, Vector2(n * (c + 1), c))
		verifier(not carte.intersects(barre), "écran de %d : la carte du guide ne couvre pas les boutons" % l)


func _sauvegarde() -> void:
	p.sauvegarder()
	verifier(p.hud._confirmation == null, "sauvegarde automatique : rien à l'écran")
	p.sauvegarder(true)
	verifier(p.hud._confirmation != null and p.hud._confirmation.is_visible_in_tree(), "sauvegarde demandée : confirmée à l'écran")


## Un arbre de la carte et un point peint de son dessin, assez haut au-dessus de son pied.
func _arbre_et_point() -> Array:
	for o in p.monde.autour(p.humain.position, 500.0):
		if o.sprite == null or not o.visible or not o.est_interactif() or not o._peut_cacher() or o._largeur < 60.0:
			continue
		var r: Rect2 = o.rect_clic()
		for i in 20:
			var q: Vector2 = r.position + r.size * Vector2(0.5, 0.15 + i * 0.03)
			if p.monde.objet_sous(q) == o and p.monde.eau_a(q) == 0 and _seul(o, q):
				return [o, q]
	return []


## Rien d'autre que « sauf » à toucher autour de q.
func _seul(sauf: Node, q: Vector2, marge := 16.0) -> bool:
	return not p.monde.autour(q, 280.0).any(func(o): return o != sauf and o.visible and o.est_interactif() and o.rect_clic().grow(marge).has_point(q))


func _voile() -> void:
	var a := _arbre_et_point()
	verifier(not a.is_empty(), "un arbre à examiner")
	if a.is_empty():
		return
	var arbre: Node = a[0]
	var q: Vector2 = a[1]
	var silex: Node = p.monde.placer_objet(_un_silex(), q + Vector2(0, 4))
	arbre.sprite.modulate.a = 0.25
	verifier(p.monde.objet_sous(q) == silex, "à travers l'arbre translucide, on touche le silex")
	verifier(p.monde.objet_sous(q + Vector2(0, 7)) == silex, "même en le frôlant")
	p.monde.retirer_objet(silex)
	silex.visible = false
	verifier(p.monde.objet_sous(q) == arbre, "sans rien derrière, l'arbre translucide se touche encore")
	# le même arbre déplacé devant l'eau
	var e: Dictionary = p.monde.eau_proche(p.humain.position, 2000.0)
	verifier(not e.is_empty(), "de l'eau dans les parages")
	if not e.is_empty():
		var avant: Vector2 = arbre.position
		p.monde.suivre(e["pos"], true)
		for o in p.monde.autour(e["pos"], 40.0):      # rien d'autre à toucher au bord (galets du départ…)
			if "def" in o and o.est_interactif():
				p.monde.retirer_objet(o)
		arbre = p.monde.placer_objet(str(arbre.def["id"]), e["pos"] + (avant - q))
		verifier(p.monde.objet_sous(e["pos"]) == arbre, "arbre opaque devant l'eau : c'est lui qu'on touche")
		arbre.sprite.modulate.a = 0.25
		var o: Node = p.monde.objet_sous(e["pos"])
		verifier(o != null and str(o.def.get("action", "")) == "boire" or o == p.monde._eau_salee, "arbre translucide devant l'eau : on touche l'eau")
		p.monde.retirer_objet(arbre)
		arbre.visible = false
		p.monde.suivre(p.humain.position, true)


## La bulle d'une jauge ou de la saison, même longue, ne couvre jamais la carte du guide (23/12).
func _bulle_et_guide() -> void:
	var h: Node = p.hud
	h.fermer_panneau()
	var carte: Control = h.guide._carte
	carte.visible = true
	carte.size = Vector2(170, 70)
	carte.position = Vector2(155, 3)
	verifier(carte.is_visible_in_tree(), "la carte du guide est là")
	var r: Rect2 = carte.get_global_rect()
	for taille in [Vector2(105, 40), Vector2(200, 40)]:
		h._etiquette.size = taille
		var t: Vector2 = h._etiquette.size
		for x in [10.0, 78.0, 140.0, r.get_center().x, r.end.x - 4.0]:
			var pos: Vector2 = h._hors_du_guide(Vector2(x + 6, 21), Vector2(x, 12))
			var bulle := Rect2(pos, t)
			verifier(not bulle.intersects(r) and bulle.position.x >= 0.0, "bulle %s, souris à %d : le guide reste lisible (%s)" % [t, x, pos])
	verifier(h._hors_du_guide(Vector2(20, 120), Vector2(14, 111)) == Vector2(20, 120), "loin du guide, la bulle suit la souris")


func _un_silex() -> String:
	var d := root.get_node("Donnees")
	for id in d.objets:
		if d.objets[id].get("action", "") == "ramasser" and d.objets[id].get("ressource", {}).has("silex"):
			return id
	return ""


func _trop_loin() -> void:
	var h: Node2D = p.humain
	var o: Node = p.monde.placer_objet(_un_silex(), h.position + Vector2(140, 0))
	p.hud._phrase.hide()
	for i in 64:
		if _seul(o, o.position, 4.0):
			break
		o.position = h.position + Vector2.from_angle(i * 0.7) * 140.0
	p.toucher_monde(o.position - Vector2(0, 2))
	var mots: Label = p.hud._phrase
	verifier(mots.visible and mots.text == "Rapproche-toi" and h.cible_objet == null, "objet hors d'atteinte : « Rapproche-toi », sans marcher")
	for i in 5:
		p.toucher_monde(o.position - Vector2(0, 2))
	var phrases: Array = p.hud._racine.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree() and l.text == mots.text)
	verifier(phrases.size() == 1, "toucher plusieurs fois : une seule phrase (%d)" % phrases.size())
	o.position = h.position + Vector2(40, 0)
	var autres: Array = p.monde.autour(o.position, 280.0).filter(func(x): return x != o and x.visible)
	for x in autres:
		x.visible = false
	p.hud._phrase.hide()
	p.toucher_monde(o.position - Vector2(0, 2))
	verifier(not mots.visible and h.cible_objet != null, "objet tout proche : on y va, sans phrase (%s)" % (o.position - h.position))
	for x in autres:
		x.visible = true
	h.annuler()
	p.monde.retirer_objet(o)
	o.visible = false


## Aucun refus muet (22/12) : un sapin qu'on ne peut pas couper dit pourquoi.
func _refus() -> void:
	var E := root.get_node("Etat")
	var T := root.get_node("Technologies")
	var h: Node2D = p.humain
	var mots: Label = p.hud._phrase
	var garde: Dictionary = T.etats.duplicate(true)
	var sac: Dictionary = E.inventaire.duplicate()
	var tenus: Dictionary = E.equipement.duplicate()
	var savoirs := []
	for t in root.get_node("Donnees").technologies:
		if "abattre" in t.get("effets", {}).get("debloque", []):
			savoirs.append(t)
	var sapin: Node = p.monde.placer_objet("sapin_1", h.position + Vector2(20, 0))
	var dit := func() -> String:
		mots.hide()
		p.agir_sur(sapin)
		return mots.text.replace("\n", " ") if mots.visible else ""
	for t in savoirs:
		T.etats[t["id"]]["etat"] = "cachee"
	verifier(dit.call() == "Il faudrait un outil tranchant.", "sapin, savoir caché : l'indice (« %s »)" % dit.call())
	T.etats[savoirs[0]["id"]]["etat"] = "eclairee"
	verifier(savoirs[0]["nom"] in dit.call(), "sapin, savoir entrevu : lequel apprendre (« %s »)" % dit.call())
	T.etats[savoirs[0]["id"]]["etat"] = "maitrisee"
	E.inventaire.clear()
	E.equipement.clear()
	verifier("biface" in dit.call(), "sapin sans outil : quel outil (« %s »)" % dit.call())
	E.ajouter({"biface": 1})
	E.equipement.clear()
	verifier("dans le sac" in dit.call(), "biface au fond du sac : le prendre en main (« %s »)" % dit.call())
	mots.hide()
	p.hud._selection = null
	p.hud._agir()
	verifier(mots.visible, "rien autour : « %s »" % mots.text)
	p.monde.retirer_objet(sapin)
	T.etats = garde
	E.inventaire = sac
	E.equipement = tenus
	mots.hide()


## Toutes les actions disent pourquoi elles échouent (demande d'Axel, 22/12).
func _refus_partout() -> void:
	var E := root.get_node("Etat")
	var D := root.get_node("Donnees")
	var h: Node2D = p.humain
	var hud: Node = p.hud
	var mots: Label = hud._phrase
	var sac: Dictionary = E.inventaire.duplicate()
	var res: Dictionary = E.reserve.duplicate()
	var temps: float = E.temps_jeu
	var place: float = E.capacite_reserve
	hud.fermer_panneau()
	E.inventaire.clear()
	E.reserve.clear()
	var dit := func(faire: Callable) -> String:
		mots.hide()
		faire.call()
		return mots.text.replace("\n", " ") if mots.visible else ""
	verifier(dit.call(p.manger) == hud.mot_refus("manger"), "rien à manger : dit")
	# une plante cueillie, puis hors saison
	var o: Node = p.monde.placer_objet("pommier_1", h.position + Vector2(24, 0))
	E.temps_jeu = 0.0
	o.epuise = true
	o.repousse_restante = 50.0
	verifier(o.pourquoi_rien() == hud.mot_refus("cueilli"), "pommier cueilli : « %s »" % o.pourquoi_rien())
	o.epuise = false
	E.temps_jeu = float(E._tribu()["duree_jour_s"]) * float(D.saisons["duree_jours"]) * 2.5
	verifier("reviens" in o.pourquoi_rien(), "pommier l'hiver : « %s »" % o.pourquoi_rien())
	hud._selection = null
	verifier("reviens" in dit.call(hud._agir), "le bouton d'action le dit aussi")
	E.temps_jeu = temps
	p.monde.retirer_objet(o)
	# dans les fenêtres : atelier, réserve, sac, boutons grisés
	hud.basculer("fabriquer")
	var at: Node = hud._panneau.find_children("*", "", true, false).filter(func(n): return n.has_method("combiner"))[0]
	verifier(dit.call(at.combiner) == hud.mot_refus("combine_vide"), "peau vide : « %s »" % dit.call(at.combiner))
	# une résine posée seule : la recette se montre en pâle et dit combien il en faut (critique du 22/12)
	E.inventaire = {"resine": 2}
	at.poser("resine", 1)
	verifier(dit.call(at.combiner) in [hud.mot_refus("combine_savoir"), hud.mot_refus("combine_manque_de") % ["Résine", 2, 1]], "résine seule : « %s »" % dit.call(at.combiner))
	var livre: Dictionary = E.recettes_connues.duplicate()
	root.get_node("Technologies").etats["emmanchement"] = {"etat": "maitrisee"}
	E.recettes_connues["cuire_resine"] = true
	at._maj_apercu()
	# la colle se cuit au feu (demande d'Axel, 23/12) : la case montre où aller
	verifier(at.choix.size() == 1 and at._choix.get_child(0).find_child("Lieu", true, false) != null, "la colle se montre, avec le feu")
	verifier(dit.call(func(): at.combiner(0)) == "Touche un feu allumé", "la toucher dit : « %s »" % dit.call(func(): at.combiner(0)))
	verifier(E.quantite("resine") == 2, "rien n'est pris")
	at.vider()
	E.inventaire = {"fibres": 3}
	root.get_node("Technologies").etats["cordes_fibres"] = {"etat": "maitrisee"}
	E.recettes_connues["tordre_cordelette"] = true
	at.poser("fibres", 2)
	verifier(at.choix.size() == 1 and at._choix.get_child(0).find_child("Fois", true, false).text == "2/3", "la cordelette se montre : 2/3")
	verifier("il en faut 3, tu en as posé 2" in dit.call(func(): at.combiner(0)), "la toucher dit : « %s »" % dit.call(func(): at.combiner(0)))
	at.poser("fibres", 1)
	verifier(at.choix.size() == 1 and at.choix[0]["exacte"], "avec la troisième, la cordelette se fait")
	E.recettes_connues = livre
	hud.fermer_panneau()
	verifier(not mots.visible or dit.call(func(): hud._placer_phrase()) == "", "la phrase part avec la fenêtre")
	E.inventaire = {"biface": 1}
	E.capacite_reserve = 0.0
	hud.basculer("sac")
	verifier(dit.call(hud.vider_le_sac) == hud.mot_refus("rien_a_ranger"), "rien à ranger : dit")
	E.inventaire["pierre"] = 5
	verifier(dit.call(hud.vider_le_sac) == hud.mot_refus("reserve_pleine"), "réserve pleine : dit")
	var b := Button.new()
	b.disabled = true
	hud.add_child(b)
	hud.expliquer(b, func(): return "Il manque : bois")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	var lache := clic.duplicate()
	lache.pressed = false
	verifier(dit.call(func(): b.gui_input.emit(clic); b.gui_input.emit(lache)) == "Il manque : bois", "un bouton grisé dit pourquoi")
	lache.global_position = Vector2(0, 40)
	verifier(dit.call(func(): b.gui_input.emit(clic); b.gui_input.emit(lache)) == "", "un doigt qui glisse dessus fait défiler, sans rien dire")
	b.queue_free()
	hud.fermer_panneau()
	E.inventaire = sac
	E.reserve = res
	E.capacite_reserve = place
	mots.hide()
	for cle in D.toucher["refus"]:
		verifier(str(D.toucher["refus"][cle]).length() <= 60, "refus « %s » court" % cle)


func _lit() -> void:
	var t := root.get_node("Technologies")
	var recette: Dictionary = {}
	for r in root.get_node("Donnees").recettes:
		if r["id"] == "etendre_lit_feuilles":
			recette = r
	var h: Node2D = p.humain
	var depart: Vector2 = h.position
	var caches := 0
	var essais := 0
	var taille: Vector2 = load("res://scripts/fabrique_sprites.gd").taille(root.get_node("Donnees").objets["lit_feuilles"]["sprite"])
	for o in p.monde.autour(depart, 450.0):
		if o.sprite == null or not o.visible or o._largeur < 60.0 or p.monde.eau_a(o.position) != 0:
			continue
		h.position = o.position - Vector2(10, 12)      # juste derrière l'arbre
		var q: Vector2 = p._point_de_pose(recette)
		if q == Vector2.INF:
			continue
		essais += 1
		if p.monde.gene_a_la_pose(q, taille, p.monde.autour(q, 280.0)) > 5.0:      # plus du tiers
			caches += 1
	h.position = depart
	verifier(essais >= 10 and caches * 10 <= essais, "lit posé derrière %d arbres : %d fois caché" % [essais, caches])
	t.etats["lit_feuilles"]["etat"] = "eclairee"
	var points: int = t.points
	p._terminer_recette(recette)
	verifier(t.etat("lit_feuilles") == "maitrisee" and t.points >= points, "le premier lit étendu apprend son savoir, sans dépenser de point")


func _soif() -> void:
	var e := root.get_node("Etat")
	var g = p.hud.guide
	var b: Dictionary = e.membre(p.humain.membre_id)["besoins"]
	e.temps_jeu = 0.4 * float(e._tribu()["duree_jour_s"])
	for id in b:
		b[id] = 100.0
	g._rappel = {}
	e.guide["rappels"] = ["soif"]                  # déjà montré plus tôt dans la partie
	b["sommeil"] = 20.0
	g._avancer(true)
	verifier(str(g.courant().get("id", "")) == "sommeil", "fatigué, l'eau pleine : « Dors »")
	verifier(g.cible_actuelle().get("objet") != null and g.cible_actuelle()["objet"].def["id"] == "lit_feuilles", "la flèche mène au lit déjà posé")
	b["eau"] = 0.0
	g._avancer(true)
	verifier(str(g.courant().get("id", "")) == "soif", "réserve d'eau vide : « Bois » passe devant « Dors »")
	g._depuis_annonce = 500.0
	g._avancer(true)
	verifier(str(g.courant().get("id", "")) == "soif", "et y reste tant qu'on n'a pas bu")
	b["eau"] = 95.0
	g._avancer(true)
	g._avancer(true)
	verifier(str(g.courant().get("id", "")) == "sommeil", "après avoir bu, « Dors » revient")


## Un outil fabriqué se prend en main, même si un autre l'occupait (le percuteur qui a servi à le tailler).
func _outil_neuf() -> void:
	var e := root.get_node("Etat")
	e.equipement.clear()
	e.ajouter({"percuteur": 1})
	e.equiper("percuteur")
	p._terminer_recette({"id": "essai", "produit": {"biface": 1}})
	verifier(e.en_main() == "biface", "le biface taillé est en main (%s)" % e.en_main())
	verifier(e.est_equipe("percuteur"), "le percuteur reste dans la barre")
	e.ajouter({"hache_polie": 1})
	e.equiper("hache_polie")
	p._terminer_recette({"id": "essai", "produit": {"biface": 1}})
	verifier(e.en_main() == "hache_polie", "la hache polie reste en main : elle coupe mieux")


## Au bouton d'action, l'entrée d'une grotte passe après tout le reste et ne répond que devant sa bouche.
func _grotte_au_bouton() -> void:
	var h: Node2D = p.humain
	var g: Node2D = null
	for o in p.monde.autour(h.position, 900.0):
		if o.def.get("passage", "") == "interieur":
			g = o
	if g == null:
		g = p.monde.placer_objet("grotte", h.position + Vector2(0, -60))
	var bouche: Vector2 = g.position + Vector2(0, g.rayon_solide)
	for o in p.monde.autour(bouche, 140.0):
		if o != g:
			o.visible = false
	verifier(p.monde.objet_proche(bouche + Vector2(0, 4), h.portee) == g, "devant la bouche, le bouton fait entrer")
	verifier(p.monde.objet_proche(bouche + Vector2(0, 24), h.portee) != g, "un peu plus loin, il ne fait plus entrer")
	var caillou: Node = p.monde.placer_objet("silex_sol", bouche + Vector2(14, 10))
	verifier(p.monde.objet_proche(bouche + Vector2(0, 4), h.portee) == caillou, "un silex à portée passe devant l'entrée")


## La phrase de fin se lit bien, quelle que soit la cause.
func _fin() -> void:
	var d := root.get_node("Donnees")
	for id in ["eau", "nourriture"]:
		verifier(str(d.besoin(id).get("mort", "")).begins_with("est mort{e} de "), "manque de %s : une vraie phrase" % id)
	var e := root.get_node("Etat")
	var fins: Array = []
	e.mort.connect(func(f): fins.append(f))
	while e.membres.size() > 1:
		e.membres.pop_back()
	var b: Dictionary = e.membres[0]["besoins"]
	b["sommeil"] = 0.0
	b["sante"] = 0.01
	e._usure(e.membres[0], 1.0)
	verifier(fins == ["est mort d'épuisement"], "mort sans sommeil : %s" % [fins])
