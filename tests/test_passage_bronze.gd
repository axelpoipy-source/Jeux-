extends SceneTree
## Passage au bronze et problèmes relevés par le critique dans sa longue partie (22/12), pour qu'ils
## ne reviennent pas :
##  - la poterie maîtrisée, un filon de pierre verte est marqué sur la carte du monde, la flèche du
##    guide y mène, les pierres vertes se ramassent autour et le pic en tire d'autres du gisement ;
##  - le grand feu de la tribu cuit le pot comme le petit ;
##  - tribu affamée : le guide prévient, puis un des siens meurt à chaque aube, confort ou non ;
##  - les naissances sont lentes et attendent les vivres ;
##  - sac plein : l'action le signale, et la jauge ne dit « 30 / 30 » que plein pour de bon ;
##  - la souris sur une jauge nomme la jauge ;
##  - la foudre n'embrase rien les premiers jours ;
##  - dans « À chercher », la molette sur un titre défile, seul un clic ouvre la fiche ;
##  - chaque arme dont on a le savoir a sa page au livre de recettes.
## Usage : godot --headless --path . -s tests/test_passage_bronze.gd

var echecs := 0
var p: Node
var D: Node
var E: Node
var T: Node
var n := 0
var Minage: GDScript          # chargés à la main : les autoloads n'existent pas encore à la compilation
var JaugePoids: GDScript


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	D = root.get_node("Donnees")
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	Minage = load("res://scripts/minage.gd")
	JaugePoids = load("res://scripts/jauge_poids.gd")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_passage_bronze.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", true)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		p.nouvelle_partie(7)
	if n == 14:
		p.hud.fermer_panneau()
		_derouler()
	return false


func _derouler() -> void:
	paused = false
	_jauges()
	_sac()
	_foudre()
	_livre()
	_molette()
	await _pierre_verte()
	_grand_feu()
	await _famine()
	_naissances()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs else 0)


func _maitriser(id: String) -> void:
	T.etats[id]["etat"] = "maitrisee"
	T.technologie_maitrisee.emit(id)


func _pierre_verte() -> void:
	var rep: Node = p.monde.reperes
	verifier(rep.position_de("malachite", p.humain.position) == null, "avant la poterie, aucun filon n'est marqué")
	_maitriser("poterie")
	var debut := Time.get_ticks_msec()
	while rep.position_de("malachite", p.humain.position) == null and Time.get_ticks_msec() - debut < 40000:
		paused = false
		await process_frame
	var pos = rep.position_de("malachite", p.humain.position)
	verifier(pos != null, "la poterie maîtrisée, un filon de pierre verte est repéré")
	if pos == null:
		return
	verifier(p.monde.atlas.marques.has("repere:filon_cuivre"), "il est marqué sur la carte du monde")
	var c: Dictionary = p.hud.guide._cible_ressource("malachite", 0)
	verifier(c.has("pos") or c.has("objet"), "la flèche du guide mène à la pierre verte")
	# on y va
	p.humain.position = pos + Vector2(0, 40)
	var filon: Node = null
	for _i in 240:
		paused = false
		await process_frame
		for o in p.monde.autour(pos, 60.0):
			if o.def.has("minage") and Minage.minerai(o) == "malachite":
				filon = o
		if filon != null:
			break
	verifier(filon != null, "sur place, il y a bien une roche à pierre verte")
	if filon == null:
		return
	verifier(filon.visible and filon.def.has("fosse") or filon.def.has("galerie"), "une fois la poterie maîtrisée, le gisement se voit (%s)" % filon.def["id"])
	verifier("verte" in Minage.nom_visible(filon), "le survol la nomme : %s" % Minage.nom_visible(filon))
	# les morceaux remontés se ramassent à la main ; creuser demande un pic (Axel, 1/1/2027)
	E.inventaire.clear()
	for o in p.monde.autour(pos, 200.0):
		if o.def["id"] == "eclat_malachite" and o.visible:
			o._agir(p.humain.membre_id, true)
	verifier(E.quantite("malachite") >= 3, "à mains nues, on ramasse la pierre verte remontée au jour (%d)" % E.quantite("malachite"))
	var avant: int = E.quantite("malachite")
	E.ajouter({"pic_andouiller": 1})
	E.equiper("pic_andouiller")
	Minage.coup(filon)
	verifier(E.quantite("malachite") > avant, "le pic en tire d'autre du gisement")


func _grand_feu() -> void:
	var o: Node = p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(30, 0))
	for id in ["cuire_pot", "cuire_viande"]:
		var r: Dictionary = p.hud.guide._recette(id)
		var pres := str(r.get("proche_de", r.get("proche", "feu_camp")))
		verifier(p.monde.objet_id_proche(pres, p.humain.position, 60.0) == o, "%s : le grand feu de la tribu convient" % r.get("nom", id))


func _famine() -> void:
	var t: Dictionary = E._tribu()
	while E.membres.size() < 5:
		E.ajouter_membre(25.0)
	E.signaler("feu_allume")
	E.signaler(t["evenement_camp"])
	E.gestion_tribu = true
	E.inventaire.clear()
	E.reserve.clear()
	E.eau_accessible = true
	var g = p.hud.guide
	verifier(g.remplie({"vivres_sous": 1}), "plus de vivres : le guide le sait")
	g._suivre_rappels()
	verifier(str(g._rappel.get("id", "")) == "tribu_faim", "le guide appelle à nourrir la tribu")
	verifier(g._urgent({"urgent": {"jamais": "feu_allume"}}) == false, "un feu déjà allumé : plus de « tu n'as pas de feu »")
	E.etat_tribu = 5.0
	E.camp_effets["bonus_etat_jour"] = 8        # un camp confortable ne rachète pas la famine
	var avant: int = E.membres.size()
	E._bilan_journalier()
	E._bilan_journalier()
	verifier(E.membres.size() == avant - 2, "affamée et à bout, la tribu perd un des siens à chaque aube (%d → %d)" % [avant, E.membres.size()])
	# bien nourrie et abreuvée, mais au bout de ses forces sous la chaleur : on ne parle pas de soif
	E.reserve["viande_cuite"] = 400
	E.eau_accessible = true
	E.etat_tribu = 0.0
	E.climat_camp = {"chaleur": 4}
	E._bilan_journalier()
	verifier("chaleur" in str(E.dernier_deces.get("fin", "")), "la mort dit sa vraie cause (%s)" % E.dernier_deces.get("fin", ""))
	E.climat_camp = {}
	await process_frame


func _naissances() -> void:
	var c: Dictionary = E._pop()["naissance"]
	while E.membres.size() < 4:
		E.ajouter_membre(25.0)
	verifier(float(c["duree_s"]) >= 2.0 * float(E._tribu()["duree_jour_s"]), "un couple met plusieurs jours à avoir un enfant")
	E._attente_naissance = 0.0
	E.etat_tribu = 100.0
	E.inventaire.clear()
	E.reserve.clear()
	E._naissances(10.0)
	verifier(E._attente_naissance == 0.0, "sans vivres, pas d'enfant en route")


func _jauges() -> void:
	p.hud._besoins.queue_redraw()
	var noms := []
	for i in D.besoins.size():
		noms.append(p.hud.nom_de_jauge(p.hud._besoins.position + Vector2(i * p.hud.PAS_RESERVOIR + 5.0, 6.0)))
	for i in D.besoins.size():
		verifier(str(noms[i]).begins_with(str(D.besoins[i]["nom"])), "la jauge se nomme : %s" % noms[i])
	# le chiffre sous chaque jauge (Axel, 23/12) : 0 à 100, et 0 seulement quand c'est vraiment vide
	verifier([0.0, 0.002, 0.254, 1.0, 4.0].map(p.hud.niveau_jauge) == [0, 1, 25, 100, 100], "le niveau s'écrit de 0 à 100")
	# une vie qui chute alerte même encore haute ; une fois la chute finie, elle se calme
	var conf: Dictionary = D.besoin("sante")["alerte_chute"]
	var cle := ["essai", "sante"]
	var t0: float = E.temps_jeu
	p.hud._noter_chute(cle, 95.0, conf)
	verifier(not p.hud.en_chute(cle), "vie stable : pas d'alerte")
	for i in 5:
		E.temps_jeu += 1.0
		p.hud._noter_chute(cle, 94.0 - i, conf)
	verifier(p.hud.en_chute(cle), "la vie tombe de 95 à 90 : alerte")
	E.temps_jeu += float(conf["repit_s"]) + 1.0
	p.hud._noter_chute(cle, 91.0, conf)
	verifier(not p.hud.en_chute(cle), "elle remonte : plus d'alerte")
	E.temps_jeu = t0
	verifier(p.hud.nom_de_jauge(Vector2(400, 200)) == "", "ailleurs, rien n'est nommé")


func _sac() -> void:
	verifier(JaugePoids._porte(29.98, 30.0) == "29,9", "presque plein : « %s / 30 »" % JaugePoids._porte(29.98, 30.0))
	verifier(JaugePoids._porte(30.0, 30.0) == "30", "plein : « 30 / 30 »")


func _foudre() -> void:
	var m: Dictionary = D.meteo["temps"]["orage"]["foudre"]
	verifier(int(m.get("jour_min", 0)) >= 2 and float(m["chance_arbre"]) <= 0.2, "la foudre épargne les premiers jours et reste rare")


func _livre() -> void:
	for id in ["fabriquer_arc", "emmancher_lance", "tailler_propulseur"]:
		var r: Dictionary = p.hud.guide._recette(id)
		verifier(not r.is_empty() and r.has("decouverte"), "%s : sa page s'ouvre avec le savoir" % r.get("nom", id))


func _molette() -> void:
	T.etats["bronze"]["etat"] = "eclairee"          # son étain reste à trouver
	p.hud._rubrique = "pistes"
	p.hud.basculer("aide")
	var tete: Control = null
	for c in p.hud._panneau.find_children("*", "Control", true, false):
		if tete == null and "text" in c and "à trouver" in str(c.text):
			tete = c
	verifier(tete != null, "« À chercher » montre un savoir entrevu")
	if tete == null:
		return
	for b in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_LEFT]:
		for appui in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = b
			ev.pressed = appui
			tete.gui_input.emit(ev)
		if b == MOUSE_BUTTON_LEFT:
			verifier(p.hud._panneau_nom == "savoir", "un clic sur le titre ouvre la fiche")
		else:
			verifier(p.hud._panneau_nom == "aide", "la molette sur le titre n'ouvre rien")
	p.hud.fermer_panneau()
	T.etats["bronze"]["etat"] = "cachee"
