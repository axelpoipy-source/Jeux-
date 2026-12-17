extends SceneTree
## Bâtiments où l'on entre, joués dans une vraie partie : on dresse un abri de branches, on y
## entre (la façade s'efface, la couche devient utilisable, le bâtiment lui-même ne l'est plus),
## on s'y repose, on en sort ; puis la hutte remplace l'abri au même endroit, survit à la
## sauvegarde sans dupliquer ses postes, et la maison en torchis demande de l'argile.
## Usage : godot --headless --path . -s tests/test_batiments.gd -- [graine]

var p: Node
var E: Node
var T: Node
var D: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func attendre(n := 1) -> void:
	for i in n:
		await process_frame


func marcher(x: float, s: float) -> void:
	var h: Node = p.humain
	for i in int(s * 60.0):
		h.aller_vers(x)
		await process_frame
		if abs(h.position.x - x) < 2.0:
			break


func recette(id: String) -> Dictionary:
	for r in D.recettes:
		if r["id"] == id:
			return r
	return {}


func apprendre(id: String) -> void:
	T.etats[id]["etat"] = "en_apprentissage"
	T.etats[id]["progression"] = {}


func construire(id: String) -> void:
	p.combiner(recette(id)["cout"])
	await attendre(2)
	while p.humain.occupe():
		await process_frame
	p.hud.fermer_panneau()   # une fiche de savoir a pu s'ouvrir (et mettre le jeu en pause)
	await attendre(2)


func compter(id: String) -> int:
	var n := 0
	for o in p.monde.places:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.def["id"] == id:
			n += 1
	return n


func entrer(b: Node) -> void:
	p.humain.aller_agir(b)
	for i in 600:
		await process_frame
		if b.batiment.ouvert and not p.humain.occupe():
			break
	await attendre(30)


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	var graine := int(args[0]) if args.size() > 0 else 7
	await attendre(3)
	await p.nouvelle_partie(graine)
	await attendre(3)
	Engine.time_scale = 8.0
	print("Graine %d" % graine)
	for o in p.monde.objets.duplicate():
		if is_instance_valid(o) and o.def.get("comportement", {}).has("predateur"):
			p.monde.objets.erase(o)
			o.free()
	var m: Node = p.monde
	var h: Node = p.humain

	# l'argile existe sur les berges, quelque part dans les continents générés
	var argile := 0
	for o in m.objets:
		if is_instance_valid(o) and o.def["id"] == "argile_sol":
			argile += 1
	verifier(argile > 0, "de l'argile sur les berges (%d)" % argile)

	# --- abri de branches
	verifier(not p.verifier_recette(recette("construire_abri_branches"))["ok"] or T.etat("abri_branches") != "cachee", "l'abri demande son savoir")
	apprendre("abri_branches")
	E.ajouter({"bois": 6, "feuilles": 4})
	verifier(p.verifier_recette(recette("construire_abri_branches"))["ok"], "avec le savoir, 6 bois et 4 feuilles, on peut dresser un abri")
	await construire("construire_abri_branches")
	var abri: Node = m.objet_place_proche("abri_branches", h.position.x, 100.0)
	verifier(abri != null and abri.batiment != null, "l'abri est posé, c'est un bâtiment")
	if abri == null:
		_fin()
		return
	verifier(abri.batiment.postes.size() == 1, "l'abri a sa couche de feuilles")
	var couche: Node = abri.batiment.postes[0]
	verifier(not abri.batiment.ouvert and abri.est_interactif(), "de dehors, on voit la façade et on peut entrer")
	verifier(not couche.est_interactif() and not couche.visible, "de dehors, la couche est cachée et hors d'usage")
	verifier(int(T.etats["abri_branches"]["progression"].get("construire_abri", 0)) >= 1 or T.etat("abri_branches") == "maitrisee", "l'objectif de l'abri avance")

	await entrer(abri)
	verifier(abri.batiment.ouvert, "toucher l'abri y fait entrer (x %.0f, abri %.0f)" % [h.position.x, abri.position.x])
	verifier(abri.sprite.modulate.a < 0.5, "dedans, la façade s'efface (%.2f)" % abri.sprite.modulate.a)
	verifier(couche.visible and couche.est_interactif(), "dedans, la couche se voit et s'utilise")
	verifier(not abri.est_interactif(), "dedans, on ne touche plus le bâtiment lui-même")
	verifier(m.abri_a(h.position.x) == abri, "dedans, on est à l'abri (froid, pluie)")
	E.membre(h.membre_id)["besoins"]["sante"] = 40.0
	h.aller_agir(couche)
	for i in 900:
		await process_frame
		if float(E.membre(h.membre_id)["besoins"]["sante"]) > 45.0 and not h.occupe():
			break
	verifier(float(E.membre(h.membre_id)["besoins"]["sante"]) > 45.0, "se reposer sur la couche rend de la santé")
	await marcher(abri.position.x + 70.0, 6.0)
	await attendre(30)
	verifier(not abri.batiment.ouvert and abri.sprite.modulate.a > 0.95, "en sortant, la façade revient")
	verifier(not couche.est_interactif(), "dehors, la couche n'est plus utilisable")

	# --- la hutte remplace l'abri au même endroit
	var x_abri: float = abri.position.x
	apprendre("abri_construit")
	E.ajouter({"bois": 6, "cuir": 4})
	await marcher(x_abri - 40.0, 6.0)
	verifier(p.verifier_recette(recette("construire_hutte_peaux"))["ok"], "près de l'abri, on peut le couvrir de peaux")
	await construire("construire_hutte_peaux")
	var hutte: Node = m.objet_place_proche("tente_peaux", x_abri, 5.0)
	verifier(hutte != null, "la hutte est à la place de l'abri")
	verifier(compter("abri_branches") == 0 and compter("couche_feuilles") == 0, "l'abri et sa couche ont disparu")
	verifier(compter("foyer_hutte") == 1 and compter("couche_peaux") == 1, "la hutte a son foyer et sa couche")

	p.sauvegarder()
	await p.charger()
	await attendre(3)
	m = p.monde
	h = p.humain
	verifier(compter("tente_peaux") == 1, "la hutte survit à la sauvegarde")
	verifier(compter("foyer_hutte") == 1 and compter("couche_peaux") == 1, "ses postes ne sont pas dupliqués au chargement")

	# --- maison en torchis : il faut de l'argile
	hutte = m.objet_place_proche("tente_peaux", x_abri, 5.0)
	apprendre("maison_torchis")
	E.ajouter({"bois": 12})
	h.placer(x_abri - 50.0)
	await attendre(3)
	verifier(not p.verifier_recette(recette("construire_maison_torchis"))["ok"], "sans argile, pas de maison")
	E.ajouter({"argile": 8})
	verifier(p.verifier_recette(recette("construire_maison_torchis"))["ok"], "avec l'argile, la maison se bâtit à la place de la hutte")
	await construire("construire_maison_torchis")
	var maison: Node = m.objet_place_proche("maison_torchis", x_abri, 5.0)
	verifier(maison != null and compter("tente_peaux") == 0, "la maison remplace la hutte")
	if maison:
		verifier(maison.batiment.postes.size() == 3, "la maison a foyer, établi et couche")
		await entrer(maison)
		verifier(maison.batiment.ouvert, "on entre dans la maison")
		var foyer: Node = null
		for po in maison.batiment.postes:
			if po.def["id"] == "foyer_hutte":
				foyer = po
		verifier(foyer != null and m.objet_id_proche("feu_camp", foyer.position.x, 40.0) == foyer, "le foyer sert de feu (cuire, tanner)")
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ")
	Engine.time_scale = 1.0
	quit(1 if echecs > 0 else 0)
