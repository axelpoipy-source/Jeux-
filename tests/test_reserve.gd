extends SceneTree
## Limite de poids du sac et zones de stockage du camp (demande d'Axel du 21/12) : chaque ressource a
## un poids, le sac plein refuse la récolte, on pose un ballot à terre et on le reprend, la peau à
## provisions paraît près du feu, une vieille partie au sac énorme s'y vide, on fabrique avec la
## réserve au camp seulement, les villageois y rangent leur récolte, tout survit à la sauvegarde.
## Usage : godot --headless --path . -s tests/test_reserve.gd

var _p: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_reserve_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	var D: Node = root.get_node("Donnees")
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 10:
		_p.hud.fermer_panneau()
		_p.hud.guide.arreter()
		_poids(E, D)
		_loin_du_camp(E)
		_camp(E)
	if _n == 14:
		_fenetre(E)
	if _n == 18:
		_sauvegarde(E)
	if _n == 40:
		verifier(E.reserve.get("bois", 0) == 40 and E.quantite_sac("bois") == 0, "la réserve survit à la sauvegarde")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false


func _poids(E: Node, D: Node) -> void:
	var t: Dictionary = D.inventaire["portage"]["poids"]
	var sans := []
	for id in D.ressources:
		if not t.has(id):
			sans.append(id)
	verifier(is_equal_approx(E.poids("feuilles"), 0.01) and is_equal_approx(E.poids("silex"), 0.3) and is_equal_approx(E.poids("pierre"), 0.8) \
			and is_equal_approx(E.poids("bois"), 1.0), "feuille 10 g, silex 300 g, caillou 800 g, bûche 1 kg (Axel)")
	verifier(sans.is_empty(), "chaque ressource a son poids %s" % str(sans))
	var inconnus := []
	for id in t:
		if not D.ressources.has(id):
			inconnus.append(id)
	verifier(inconnus.is_empty(), "aucun poids pour une ressource inconnue %s" % str(inconnus))
	var lourds := []
	for o in D.objets.values():
		if o.get("ressource") is Dictionary and not o.has("chasse") and E.poids_de(o["ressource"]) > float(D.inventaire["portage"]["base"]):
			lourds.append(o["id"])
	verifier(lourds.is_empty(), "un sac vide porte toute récolte, hors gibier (ballot) %s" % str(lourds))
	for r in D.recettes:
		if not r.get("camp", false) and E.poids_de(r.get("cout", {})) > float(D.inventaire["portage"]["base"]):
			lourds.append(r["id"])
	verifier(lourds.is_empty(), "un sac vide porte de quoi faire chaque recette de l'atelier %s" % str(lourds))


func _loin_du_camp(E: Node) -> void:
	E.inventaire.clear()
	E.equipement.clear()
	var base: float = E.capacite_sac()
	E.ajouter({"panier": 1})
	verifier(E.capacite_sac() == base + 15.0, "le panier fait porter plus")
	E.ajouter({"bois": int(E.poids_libre()) - 1})
	var k: Node = _p.monde
	var h: Node2D = _p.humain
	var o: Node = k.placer_objet("branche", h.position + Vector2(10, 0)) if root.get_node("Donnees").objets.has("branche") else null
	if o == null:
		for d in root.get_node("Donnees").objets.values():
			if d.get("action", "") == "ramasser" and d.get("ressource", {}).has("bois") and not d.has("requiert"):
				o = k.placer_objet(d["id"], h.position + Vector2(10, 0))
				break
	verifier(o != null and o.verifier()["ok"], "un sac presque plein ramasse encore")
	E.ajouter({"pierre": 2})
	var v: Dictionary = o.verifier()
	verifier(not v["ok"] and v.get("trop_lourd", false), "un sac plein refuse la récolte")
	var trop := [0]
	E.sac_plein.connect(func(): trop[0] += 1)
	_p.agir_sur(o)
	verifier(trop[0] == 1, "le refus se voit (sac qui tremble)")
	var phrase: Label = _p.hud._phrase
	verifier(phrase.visible and phrase.text.begins_with("Ton sac est plein"), "et une petite phrase le dit (« %s »)" % phrase.text)
	k.retirer_objet(o)
	verifier(E.trop_charge(), "au-delà de la limite, on est trop chargé")
	# s'alléger : un ballot à terre, repris ensuite
	var bois: int = E.quantite("bois")
	verifier(_p.camp.poser_a_terre("bois", 10) and _p.camp.poser_a_terre("pierre", 2), "on pose à terre")
	var ballots := []
	for q in k.places:
		if is_instance_valid(q) and q.def["id"] == "ballot":
			ballots.append(q)
	verifier(ballots.size() == 1 and ballots[0].contenu == {"bois": 10, "pierre": 2} and E.quantite("bois") == bois - 10, "tout va dans le même ballot")
	var copie: Dictionary = JSON.parse_string(JSON.stringify(ballots[0].vers_dict()))
	ballots[0].contenu = {}
	ballots[0].depuis_dict(copie)
	verifier(ballots[0].contenu == {"bois": 10, "pierre": 2}, "le ballot garde son contenu dans la sauvegarde")
	E.retirer({"bois": 12})
	ballots[0].agir(h.membre_id)
	verifier(E.quantite("bois") == bois - 12 and ballots[0].is_queued_for_deletion(), "on reprend le ballot, il disparaît")


func _camp(E: Node) -> void:
	var k: Node = _p.monde
	var camp: Node = _p.camp
	var h: Node2D = _p.humain
	E.inventaire.clear()
	E.equipement.clear()
	# une partie d'avant la limite : un sac énorme
	E.ajouter({"bois": 200, "biface": 1})
	k.placer_objet("feu_tribu", h.position + Vector2(0, 24))
	E.fixer_tribu()
	camp._maj_effets()
	camp.maj_reserve()
	verifier(camp.depots().size() == 1, "une peau à provisions s'étale près du feu")
	verifier(E.reserve.get("bois", 0) == 200 and E.quantite_sac("biface") == 1, "le vieux sac énorme s'y vide, l'outil reste en main")
	verifier(E.quantite("bois") == 200 and E.possede({"bois": 150}), "au camp, on se sert de la réserve")
	verifier(camp.depots()[0].sprite.animation == "plein", "la peau pleine se voit")
	E.reserve = {"bois": 40}
	verifier(E.reprendre("bois", 1000) == int(floor(E.capacite_sac() - E.poids("biface"))), "on ne reprend que ce qu'on peut porter")
	E.tout_deposer()
	# loin du camp : le sac seul
	var avant := h.position
	h.position += Vector2(3000, 0)
	camp.maj_reserve()
	verifier(E.quantite("bois") == 0 and not E.au_camp, "loin du camp, la réserve reste au camp")
	E.ajouter({"silex": 2})
	# un villageois, lui, remplit la réserve et bâtit avec elle
	E.portee_stock = "tribu"
	E.ajouter({"pierre": 3})
	verifier(E.possede({"bois": 40}) and not E.possede({"silex": 1}), "les villageois comptent sur la réserve, pas sur le sac")
	E.portee_stock = ""
	verifier(E.reserve.get("pierre", 0) == 3 and E.quantite_sac("pierre") == 0, "leur récolte va à la réserve")
	E.reserve["pierre"] = 1000
	E.portee_stock = "tribu"
	verifier(not E.peut_porter({"bois": 1}) and E.peut_porter({"mure": 1}), "réserve pleine : ils ne rapportent plus que des vivres")
	E.portee_stock = ""
	E.reserve.erase("pierre")
	# la tribu mange sur la réserve même quand le meneur est loin
	E.reserve["viande_cuite"] = 20
	E._bilan_journalier()
	verifier(int(E.reserve.get("viande_cuite", 0)) < 20, "la tribu mange dans la réserve")
	E.reserve.erase("viande_cuite")
	E.inventaire.erase("silex")
	h.position = avant
	camp.maj_reserve()
	# les bâtiments de stockage ajoutent de la place
	var c0: float = E.capacite_reserve
	k.placer_objet("remise", h.position + Vector2(60, 40))
	camp.maj_reserve()
	verifier(E.capacite_reserve == c0 + 350.0, "une remise agrandit la réserve")
	E.ajouter({"bois": 5})
	_p.agir_sur(camp.depots()[0])


func _fenetre(E: Node) -> void:
	var hud: Node = _p.hud
	verifier(hud._panneau_nom == "reserve", "toucher la peau ouvre la réserve")
	verifier(is_instance_valid(hud._croix), "la fenêtre a sa croix rouge")
	var f: Node = hud._panneau.find_child("Reserve", true, false)
	verifier(f != null, "la fenêtre montre le sac et la réserve")
	if f:
		f._ranger("bois", 1, null)
		verifier(E.quantite_sac("bois") == 4 and E.reserve["bois"] == 41, "toucher range une chose")
		f._prendre("bois", 1, null)
		f.find_child("Vider", true, false).pressed.emit()
		verifier(E.quantite_sac("bois") == 0 and E.quantite_sac("biface") == 1, "vider le sac garde les outils")
	E.reserve["bois"] = 40
	hud.fermer_panneau()
	hud.basculer("sac")


func _sauvegarde(E: Node) -> void:
	verifier(_p.hud._panneau.find_child("PiedDuSac", true, false) != null, "le sac montre son poids")
	_p.hud.fermer_panneau()
	_p.sauvegarder()
	E.reserve.clear()
	_p.charger()
