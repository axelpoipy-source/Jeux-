extends SceneTree
## Défauts relevés par le critique (22/12), pour qu'ils ne reviennent pas :
##  - le guide ne dit plus « touche le sol » (on ne marche plus au clic) ;
##  - un arbre ne se nomme (et ne se touche) que sur son dessin, pas sur l'herbe de son cadre ;
##  - « Reste près du feu » seulement s'il y a un feu, un autre conseil sinon ;
##  - deux noms voisins de l'arbre des savoirs ne se touchent jamais, à aucun âge ;
##  - la carte du guide ne recouvre aucun bouton, même sur un écran étroit au doigt ;
##  - la sauvegarde demandée par le joueur se confirme à l'écran.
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
		p.nouvelle_partie(7)
	if n < 14:
		return false
	p.hud.fermer_panneau()
	_mots()
	_dessins()
	_nuit()
	_arbre()
	_ecran()
	_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs else 0)
	return true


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
	var police := ThemeDB.fallback_font
	for a in d.ages:
		var arbre = load("res://scripts/arbre_savoirs.gd").new()
		arbre.construire(a["id"])
		var rects := []
		var touchent := 0
		for id in arbre._pos:
			var w := police.get_string_size(d.technologies_par_id[id]["nom"], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var r := Rect2(arbre._pos[id].x - w / 2, arbre._pos[id].y + arbre.R + 2, w, 9)
			if r.position.x < 0 or r.end.x > arbre.custom_minimum_size.x:
				touchent += 1
			for autre in rects:
				if r.grow_individual(3, 0, 3, 0).intersects(autre):
					touchent += 1
			rects.append(r)
		verifier(touchent == 0, "arbre %s : %d noms, aucun ne se touche ni ne déborde (%d)" % [a["id"], rects.size(), touchent])
		arbre.free()
	t.etats = avant


func _ecran() -> void:
	var hud = p.hud
	hud._taille_barre(true)
	var c: float = hud._cote_barre()
	verifier(c >= 28.0, "au doigt, les icônes du haut font au moins 28 unités (%d)" % c)
	for l in [480.0, 600.0, 700.0]:
		var ecran := Vector2(l, 270)
		hud._boutons.position.x = l - 4 - 7 * (c + 1)
		var g = hud.guide
		var carte := Rect2(g._place_carte(ecran), g._carte.size)
		var barre := Rect2(hud._boutons.position, Vector2(7 * (c + 1), c))
		verifier(not carte.intersects(barre), "écran de %d : la carte du guide ne couvre pas les boutons" % l)


func _sauvegarde() -> void:
	p.sauvegarder()
	verifier(p.hud._confirmation == null, "sauvegarde automatique : rien à l'écran")
	p.sauvegarder(true)
	verifier(p.hud._confirmation != null and p.hud._confirmation.is_visible_in_tree(), "sauvegarde demandée : confirmée à l'écran")
