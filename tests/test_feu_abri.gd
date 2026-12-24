extends SceneTree
## Une flamme dans l'abri en branches (Axel, 24/12 : « interdis pas les feux, préviens une première fois ;
## s'ils le mettent, ça prend feu ») : un avertissement par partie, puis le foyer se pose, les murs prennent,
## on est chassé dehors brûlé mais vivant, l'incendie traverse une sauvegarde, l'abri s'effondre et ses
## outils se retrouvent. Une maison de torchis, elle, ne brûle pas. Le râtelier garde les outils.
## Une hutte ne s'efface pas quand la flèche montre quelque chose derrière elle.
## Le temps se compte en secondes de jeu. Usage : godot --headless --path . -s tests/test_feu_abri.gd

var _partie: Node
var _etat: Node
var _don: Node
var _n := 0
var _t := 0.0
var _total := 0.0
var _etape := 0
var _ok := true
var _abri: Node
var _ratelier: Node
var _sante := 0.0


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_don = root.get_node("Donnees")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_feu_abri_test.json"
	_etat.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _suivante() -> void:
	_etape += 1
	_t = 0.0


func _recette(id: String) -> Dictionary:
	return _partie.camp.recette(id)


func _planter(id: String) -> Node:
	var k: Node = _partie.monde
	var p: Vector2 = k.gen.depart
	for o in k.autour(p, 110.0):
		k.retirer_objet(o)
	var o: Node = k.placer_objet(id, p)
	_partie.humain.annuler()
	_partie.humain.position = p + Vector2(0, o.rayon_solide + 14.0)
	return o


func _poser(id: String) -> Node:
	var it: Node = _partie.interieurs
	var r := _recette(id)
	for m in r["cout"]:
		_etat.inventaire[m] = 10
	return it.poser(r, it.proposer(r, _partie.humain.position))


func _dedans() -> bool:
	return _partie.monde.dedans(_partie.humain.position)


func _process(delta: float) -> bool:
	_n += 1
	_t += delta
	_total += delta
	if _total > 200.0:
		print("ÉCHOUÉ (délai, étape %d)" % _etape)
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var it: Node = _partie.interieurs
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			for id in _don.ressources:
				if _etat.est_outil(id):
					verifier(ResourceLoader.exists("res://assets/sprites/interieurs/pendus/%s.png" % id), "%s se voit au râtelier" % id)
			var savoirs: Node = root.get_node("Technologies")
			for s in savoirs.etats:
				savoirs.etats[s]["etat"] = "maitrisee"
			_abri = _planter("maison_torchis")
			it.entrer(_abri)
			_suivante()
		1:
			if _t < 1.5:
				return false
			var rang: int = it.rang_ici()
			verifier(not it.risque(_recette("poser_foyer"), rang), "un foyer ne menace pas le torchis")
			verifier(_poser("poser_foyer") != null, "il s'y pose")
			# ---- le râtelier
			_ratelier = _poser("poser_ratelier")
			verifier(_ratelier != null and _ratelier.crochets() == 6, "un râtelier à six crochets")
			_etat.inventaire.clear()
			for id in ["biface", "lance", "arc", "hache_polie", "epieu", "pic_pierre", "racloir"]:
				_etat.inventaire[id] = 1
			_partie.agir_sur(_ratelier)
			_suivante()
		2:
			if _t < 1.0:
				return false
			verifier(_partie.hud._panneau_nom == "ratelier", "le toucher ouvre sa fenêtre")
			var cases: Array = root.find_child("Sac", true, false).get_children().filter(func(c): return c.has_meta("ressource"))
			verifier(cases.size() == 7, "elle montre les outils du sac (%d)" % cases.size())
			cases[0].pressed.emit()
			_suivante()
		3:
			if _t < 0.5:
				return false
			verifier(_ratelier.outils_pendus() == 1 and root.find_child("Pendus", true, false).get_children().any(func(c): return c.has_meta("ressource")), "toucher un outil le pend, la fenêtre suit")
			for id in ["biface", "lance", "arc", "hache_polie", "epieu", "pic_pierre", "racloir"]:
				if _etat.inventaire.get(id, 0) > 0:
					it.pendre(_ratelier, id)
			verifier(_ratelier.outils_pendus() == 6 and _etat.inventaire.size() == 1, "six y tiennent, le septième reste au sac")
			verifier(_ratelier._pendus.size() == 6, "on les y voit tous")
			_etat.inventaire["bois"] = 1
			it.decrocher(_ratelier, "lance")
			verifier(not it.pendre(_ratelier, "bois"), "du bois n'est pas un outil")
			verifier(_etat.inventaire.get("lance", 0) == 1 and _ratelier._pendus.size() == 5, "un outil se reprend")
			_partie.hud.fermer_panneau()
			_partie.sauvegarder()
			_partie.charger()
			_suivante()
		4:
			if _t < 1.5:
				return false
			for o in k.places:
				if o.def["id"] == "ratelier_outils":
					_ratelier = o
				elif o.def["id"] == "maison_torchis":
					_abri = o
			verifier(_ratelier.outils_pendus() == 5 and _ratelier._pendus.size() == 5, "la sauvegarde les garde pendus")
			verifier(not _abri.en_feu(), "la maison de torchis ne brûle pas")
			var avant: int = _etat.inventaire.get("biface", 0)
			it.reprendre(_ratelier)
			var rendus := 0
			for id in ["biface", "arc", "hache_polie", "epieu", "pic_pierre", "racloir"]:
				rendus += int(_etat.inventaire.get(id, 0))
			verifier(rendus == 6, "reprendre le râtelier rend ses outils (%d, %d)" % [rendus, avant])
			it.sortir()
			_suivante()
		5:
			if _t < 1.5:
				return false
			_etat.evenements_vus.erase("averti_feu")
			_abri = _planter("abri_branches")
			it.entrer(_abri)
			_suivante()
		6:
			if _t < 1.5:
				return false
			var rang: int = it.rang_ici()
			verifier(it.risque(_recette("poser_foyer"), rang) and not it.risque(_recette("poser_natte"), rang), "dans les branches, une flamme est un risque")
			verifier(it.refus(_recette("poser_foyer"), rang) == "", "mais rien n'est interdit")
			for m in _recette("poser_foyer")["cout"]:
				_etat.inventaire[m] = 10
			_partie.hud.basculer("camp")
			_suivante()
		7:
			if _t < 1.0:
				return false
			var carte: Button = root.find_child("poser_foyer", true, false)
			verifier(carte.find_child("Risque", true, false) != null, "la carte du foyer porte une flamme")
			carte.pressed.emit()
			verifier(_partie.placement.is_empty() and _partie.hud._avis_camp.visible and "brûle" in _partie.hud._avis_camp.text, "la première fois, on prévient")
			carte.pressed.emit()
			verifier(not _partie.placement.is_empty(), "la seconde, le foyer se pose")
			_partie.annuler_placement()
			for o in k.places.duplicate():
				if o.def["id"] == "ballot":
					k.retirer_objet(o)
			for o in it.meubles(it.rang_ici()):
				it.reprendre(o)
			_ratelier = _poser("poser_ratelier")
			verifier(_ratelier != null, "un râtelier tient dans l'abri")
			_etat.inventaire["biface"] = 1
			it.pendre(_ratelier, "biface")
			verifier(_poser("poser_foyer") != null, "un foyer aussi")
			_etat.inventaire.clear()
			_sante = _etat.membre(h.membre_id)["besoins"]["sante"]
			_suivante()
		8:
			if not _abri.en_feu():
				if _t > 12.0:
					verifier(false, "l'abri prend feu")
					quit(1)
					return true
				return false
			verifier(_t > 3.0 and _dedans(), "l'abri prend feu après %.1f s" % _t)
			verifier(not _abri.verifier()["ok"], "on n'y entre plus")
			_suivante()
		9:
			if _t < 5.0:
				return false
			verifier(k._piece._feu != null and k._piece._feu.sprite_frames.get_animation_names().size() > 0, "les murs brûlent autour de nous")
			_partie.sauvegarder()
			_partie.charger()
			_suivante()
		10:
			if _t < 1.0:
				return false
			for o in k.places:
				if o.def["id"] == "abri_branches":
					_abri = o
			verifier(_abri.en_feu() and _abri.part_brulee() > 0.08, "l'incendie reprend où il en était (%.2f)" % _abri.part_brulee())
			_suivante()
		11:
			if _dedans():
				if _t > 20.0:
					verifier(false, "on est chassé dehors")
					quit(1)
					return true
				return false
			var s: float = _etat.membre(h.membre_id)["besoins"]["sante"]
			verifier(s < _sante - 10.0 and s > 0.0, "chassé dehors, brûlé mais vivant (%.0f -> %.0f)" % [_sante, s])
			_suivante()
		12:
			if is_instance_valid(_abri) and k.places.has(_abri):
				if _t > 60.0:
					verifier(false, "l'abri s'effondre")
					quit(1)
					return true
				return false
			var reste := {}
			for o in k.places:
				if o.def["id"] == "ballot":
					reste.merge(o.contenu)
			verifier(reste.get("biface", 0) == 1 and reste.get("pierre", 0) >= 4 and not reste.has("bois"), "restent les outils et les pierres, pas le bois %s" % str(reste))
			# ---- la flèche montre une chose derrière une hutte
			_abri = _planter("maison_torchis")
			h.position = _abri.position + Vector2(0, 40)
			var but: Node = k.placer_objet("lit_feuilles", _abri.position - Vector2(0, 20))
			_partie.set_process(false)
			_partie.hud.fermer_panneau()
			if _partie.hud.get("guide") != null:
				_partie.hud.guide.set_process(false)
			set_meta("but", but)
			_suivante()
		13:
			k.a_voir = get_meta("but")
			_abri.surveiller_personnage()
			if _t < 1.5:
				return false
			var a: float = _abri.sprite.modulate.a
			verifier(a > 0.6, "la hutte reste bien visible (%.2f)" % a)
			h.position = _abri.position - Vector2(0, 12)
			_suivante()
		14:
			_abri.surveiller_personnage()
			if _t < 1.5:
				return false
			verifier(_abri.sprite.modulate.a < 0.5, "elle s'efface à moitié si l'on passe derrière (%.2f)" % _abri.sprite.modulate.a)
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
	return false
