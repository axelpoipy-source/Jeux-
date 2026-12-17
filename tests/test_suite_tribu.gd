extends SceneTree
## Vérifie la marche en tribu : les membres recrutés suivent en file celui que le joueur dirige,
## jusqu'à ce que le feu de la tribu (grand foyer cerclé de pierres) soit allumé. Le feu fixe
## alors le camp : les membres restent autour, et les besoins se comptent par jour.
## Usage : godot --headless --path . -s tests/test_suite_tribu.gd

var p: Node
var E: Node
var Donnees: Node
var Technologies: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	Donnees = root.get_node("Donnees")
	Technologies = root.get_node("Technologies")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func attendre_s(s: float) -> void:
	await create_timer(s).timeout


func _jouer() -> void:
	await process_frame
	await p.nouvelle_partie(11)
	await process_frame
	var chef: Node2D = p.humain
	var x0: float = chef.position.x
	# deux recrues rencontrées un peu plus loin
	for i in 2:
		p.monde.position_arrivee = x0 + 60.0 + i * 10.0
		E.ajouter_membre(-1)
		E.signaler("membre_recrute")
	await process_frame
	verifier(p.humains.size() == 3, "deux recrues rejoignent le meneur")
	verifier(not E.gestion_tribu, "sans feu de la tribu, pas de gestion par jour (3 membres)")
	# le meneur marche vers l'ouest : les recrues le suivent, derrière lui (à l'est)
	var but := x0 - 150.0
	if p.monde.borner(x0, but) != but:
		but = x0 + 150.0
	chef.aller_vers(but)
	await attendre_s(5.0)
	var cote: float = signf(x0 - but)
	var tous_suivent := true
	var tous_derriere := true
	for h in p.humains.values():
		if h == chef:
			continue
		if absf(h.position.x - chef.position.x) > 60.0:
			tous_suivent = false
		if signf(h.position.x - chef.position.x) != cote:
			tous_derriere = false
	verifier(absf(chef.position.x - but) < 2.0, "le meneur est arrivé")
	verifier(tous_suivent, "les recrues l'ont suivi (moins de 60 px)")
	verifier(tous_derriere, "elles marchent derrière lui, pas devant")
	# changer de meneur : les autres suivent le nouveau
	var autre: Node2D = null
	for h in p.humains.values():
		if h != chef:
			autre = h
	p.selectionner(autre)
	verifier(p.rang_dans_la_file(chef) == 0 or p.rang_dans_la_file(chef) == 1, "l'ancien meneur suit le nouveau")
	p.selectionner(chef)
	# le feu de la tribu
	var r: Dictionary = {}
	for rec in Donnees.recettes:
		if rec["id"] == "allumer_feu_tribu":
			r = rec
	verifier(not r.is_empty(), "la recette du feu de la tribu existe")
	E.ajouter({"bois": 20, "pierre": 10, "silex": 2})
	E.signaler("feu_allume")
	Technologies.etats["maitrise_feu"]["etat"] = "en_apprentissage"
	verifier(p.verifier_recette(r)["ok"], "la tribu peut allumer son feu")
	# dans l'atelier, poser bois et pierre sur la peau et combiner : la recette est trouvée
	var res: Dictionary = p.combiner(r["cout"])
	verifier(res.get("resultat", "") == "reussi", "en combinant bois et pierre, le feu de la tribu s'allume")
	verifier(E.recette_connue("allumer_feu_tribu"), "la recette est notée dans le livre")
	await attendre_s(float(r["duree"]) + 0.5)
	var feu: Node = p.feu_tribu()
	verifier(feu != null, "le feu de la tribu est posé")
	verifier(E.gestion_tribu, "le feu fixe la tribu : besoins comptés par jour")
	verifier(feu != null and absf(p.position_camp() - feu.position.x) < 0.5, "le camp est au feu de la tribu")
	verifier(not p.verifier_recette(r)["ok"], "un seul feu de la tribu")
	verifier(p.monde.objet_place_proche("feu_camp", feu.position.x, 10.0) != null, "il sert de feu (cuire, éloigner les bêtes)")
	for h in p.humains.values():
		verifier(p.rang_dans_la_file(h) == -1, "%s ne suit plus : reste autour du feu" % E.membre(h.membre_id)["nom"])
	# le meneur s'éloigne : les autres restent près du feu
	chef.aller_vers(feu.position.x + 300.0)
	await attendre_s(8.0)
	var r_errance := float(Donnees.population["autonomie"]["rayon_errance_px"])
	var pres := true
	for h in p.humains.values():
		if h != chef and absf(h.position.x - feu.position.x) > r_errance + 20.0:
			pres = false
	verifier(pres, "les autres restent autour du feu")
	# sauvegarde : le feu et la gestion persistent
	var d: Dictionary = p.monde.vers_dict()
	var trouve := false
	for pl in d["places"]:
		if pl["id"] == "feu_tribu":
			trouve = true
	verifier(trouve, "le feu de la tribu est sauvegardé")
	_fin()


func _fin() -> void:
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
