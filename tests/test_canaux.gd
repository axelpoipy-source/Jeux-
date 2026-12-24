extends SceneTree
## Les canaux de pierre (demande d'Axel du 24/12 : « des canaux en pierre qui amènent l'eau au champ et au
## bâtiment qui en demande ») : l'eau entre par la rive, court de section en section, arrose les champs et
## sert les bâtiments ; il n'y a plus d'aqueduc ; une partie d'avant garde sa fontaine et ses savoirs.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_canaux.gd

var Aide: GDScript
var En: GDScript

var _echecs := 0
var _p: Node
var _n := 0


func _initialize() -> void:
	Aide = load("res://tests/aide_canaux.gd")
	En = load("res://scripts/enceinte.gd")
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_canaux.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func verifier(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 10:
		_essais()
	return false


func _essais() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var donnees = root.get_node("Donnees")
	var k: Node = _p.monde
	var ca: Node = k.canaux
	var camp: Node = _p.camp
	verifier(not donnees.objets.has("aqueduc") and not techno.etats.has("aqueduc") and not donnees.recettes.any(func(r): return r["id"] == "batir_aqueduc"), "plus d'aqueduc dans le jeu")

	var site: Dictionary = Aide.rive(k, _p.humain.position, 12)
	verifier(not site.is_empty(), "une rive où creuser")
	if site.is_empty():
		return _finir()
	var t: Vector2i = site["tete"]
	var d: Vector2i = site["dir"]
	var cote := Vector2i(-d.y, d.x)
	var bout := t + d * 9
	_p.humain.position = En.centre_de(t + d * 5)
	for i in 60:
		await process_frame
	Aide.vider(k, En.centre_de(t + d * 5), 330.0)
	k.placer_objet("feu_tribu", En.centre_de(t + d * 5 - cote * 6))
	for id in ["irrigation", "beton", "eau_courante", "bains", "poterie", "agriculture"]:
		techno.maitriser(id)
	_p.hud.fermer_panneau()
	paused = false

	# un champ et une fontaine, au bout
	var ch: Node = k.champs
	var c1: Vector2i = ch.case_de(En.centre_de(t + d * 7) + Vector2(cote) * 30.0)
	ch._ouvrir(c1, {"c": "", "t": 0.0, "av": ""})
	var loin: Vector2i = ch.case_de(En.centre_de(t + d * 7) + Vector2(cote) * 90.0)
	ch._ouvrir(loin, {"c": "", "t": 0.0, "av": ""})
	var fo: Node = k.placer_objet("fontaine", En.centre_de(bout + d * 2) + Vector2(0, 14 if d.y == 0 else 0))
	camp._maj_effets()
	verifier(ca.assoiffe(fo) and not etat.camp_effets.get("eau_potable", false), "sans canal, la fontaine est à sec et ne donne rien")
	verifier(fo.verifier()["ok"] == false, "on ne boit pas à une fontaine à sec : %s" % fo.verifier()["raison"])

	# du doigt : le tracé dit d'avance où ira l'eau
	etat.ajouter({"pierre": 60})
	_p.commencer_placement(camp.recette("batir_canal"))
	var tr: Node = _p.hud.trace
	verifier(tr.actif and tr.famille == "canal", "choisir le canal ouvre le tracé")
	for i in range(3, 10):
		tr._ajouter(t + d * i)
	tr._changer()
	verifier(tr._etat == "sec" and tr.neuf.size() == 7, "un canal qui ne touche pas la rivière : on le dit")
	for i in 3:
		tr._ajouter(t + d * i)
	tr._changer()
	verifier(tr._etat == "coule" and tr._arrosees == 1, "raccordé à la rive : l'eau coulera, une case de champ arrosée (%s, %d)" % [tr._etat, tr._arrosees])
	verifier(int(tr.prix().get("pierre", 0)) == 20, "deux pierres par section")
	verifier(not ca.posable(t - d, false, "canal")["ok"], "on ne creuse pas dans l'eau")
	tr.valider()
	await process_frame
	ca.a_jour()
	verifier(ca.plans.size() == 10 and ca.coule.is_empty(), "dix plans posés, pas encore d'eau")

	# les villageois et le joueur le montent section par section
	for i in 10:
		var o: Node = ca.a(t + d * i).get("o")
		var garde := 0
		while is_instance_valid(o) and not o.is_queued_for_deletion() and not o.chantier.is_empty() and garde < 20:
			o.agir(_p.humain.membre_id)
			garde += 1
	await process_frame
	ca.a_refaire()
	ca.a_jour()
	verifier(ca.murs.size() == 10 and ca.coule.size() == 10, "bâti, l'eau y court d'un bout à l'autre (%d, %d)" % [ca.murs.size(), ca.coule.size()])
	verifier(ca.prises.is_empty() == false or ca.puise(t, [d]) == -d, "elle entre par la rive")
	verifier(ch.arrosee(c1) and not ch.arrosee(loin), "le champ au bord est arrosé, celui d'à côté non")
	ch._poser(c1, {"c": ch.conf()["cultures"].keys()[0], "t": etat.temps_jeu, "av": ""})
	ch._poser(loin, ch.cases[c1].duplicate())
	etat.temps_jeu += 200.0
	verifier(ch.part(c1) > ch.part(loin), "arrosé, le blé pousse plus vite (%.2f contre %.2f)" % [ch.part(c1), ch.part(loin)])
	verifier(ch.rendement(true) == ch.rendement() + 2, "et rend deux grains de plus")
	ca._servis.clear()
	camp._maj_effets()
	verifier(not ca.assoiffe(fo) and etat.camp_effets.get("eau_potable", false), "la fontaine coule : toute la tribu a de l'eau")
	verifier(fo.verifier()["ok"], "on y boit")
	verifier(not ca.bloque(En.centre_de(t + d * 5), 6.0) and not k.enceinte.bloque(En.centre_de(t + d * 5), 6.0), "un canal n'arrête personne")
	verifier(k.enceinte.murs.is_empty() and not k.enceinte.fermee, "un canal n'est pas un mur")

	# une section retirée : l'eau s'arrête là
	k.retirer_objet(ca.a(t + d * 4)["o"])
	ca.a_refaire()
	ca.a_jour()
	verifier(ca.coule.size() == 4 and not ch.arrosee(c1) and ca.assoiffe(fo), "canal coupé : tout sèche plus loin")
	Aide.creuser(k, [t + d * 4])
	verifier(ca.coule.size() == 10, "réparé, l'eau revient")

	# les ateliers et les bains
	var pot: Node = k.placer_objet("four_potier", En.centre_de(t + d * 6 - cote * 2) + Vector2(0, 8))
	var pot2: Node = k.placer_objet("four_potier", En.centre_de(t + d * 6 - cote * 9))
	verifier(ca.facteur_duree(pot) < 1.0 and ca.facteur_duree(pot2) == 1.0 and pot.duree_usage() < pot2.duree_usage(), "le potier au bord du canal va plus vite")
	var bain: Node = k.placer_objet("bains", En.centre_de(t + d * 9 + cote * 9))
	verifier(ca.assoiffe(bain), "les bains loin de l'eau attendent")
	k.placer_objet("puits", bain.position + Vector2(50, 0))
	ca._servis.clear()
	verifier(not ca.assoiffe(bain), "un puits à côté leur suffit")

	# la sauvegarde, et celle d'avant
	var d2: Dictionary = k.vers_dict()
	verifier(d2["places"].filter(func(e): return e["id"] == "canal").size() == 10, "le canal est dans la sauvegarde")
	var vieux: Array = En.renouer([{"id": "aqueduc", "x": 100, "y": 100, "etat": {}}, {"id": "canal", "x": 47, "y": 52, "etat": {}}])
	verifier(vieux[0]["id"] == "fontaine" and Vector2(vieux[1]["x"], vieux[1]["y"]) == En.centre_de(En.case_de(Vector2(47, 52))), "un ancien aqueduc devient une fontaine, un ancien canal rejoint la grille")
	var s: Dictionary = techno.vers_dict()
	var vs := s.duplicate(true)
	vs["aqueduc"] = vs["eau_courante"]
	vs.erase("eau_courante")
	techno.depuis_dict(vs)
	verifier(techno.etat("eau_courante") == "maitrisee", "qui maîtrisait l'aqueduc maîtrise l'eau courante")
	_finir()


func _finir() -> void:
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ")
	quit(0 if _echecs == 0 else 1)
