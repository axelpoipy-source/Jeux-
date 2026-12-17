extends SceneTree
## Chaque geste exige le bon outil équipé, et la pêche marche comme le joueur la fait (retours
## d'Axel : « je n'arrive pas à pêcher alors que j'ai le harpon équipé », « j'ai réussi à couper
## un arbre avec un harpon ») :
##  - harpon en main : pas d'arbre abattu ni de bête chassée ; biface en main : l'arbre tombe ;
##    lance : la chasse marche, et la lance part de la main (projectile) ;
##  - on touche un poisson qui nage, le personnage va au bord de l'eau et le harponne ;
##  - au bord de l'eau, le bouton d'action vise le poisson à portée plutôt que boire.
## Usage : godot --headless --path . -s tests/test_outils.gd -- [premiere_graine] [nombre]

var p: Node
var E: Node
var T: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	E.effacer_sauvegarde()
	_demarrer()


## La partie ne se crée qu'une image plus tard, une fois les données chargées par les autochargements
## (sinon sa création lit des dictionnaires encore vides).
func _demarrer() -> void:
	await process_frame
	var d: Node = root.get_node("Donnees")
	if d.generation.is_empty():
		d.charger()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _poissons() -> Array:
	var res := []
	for o in p.monde.tous_les_objets():
		if is_instance_valid(o) and o.def.has("aquatique") and o.def.get("action", "") == "pecher" and o.est_interactif():
			res.append(o)
	return res


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	var premiere := int(args[0]) if args.size() > 0 else 1
	var nombre := int(args[1]) if args.size() > 1 else 6
	var essais := 0
	var reussis := 0
	var bouton := 0
	var bouton_ok := 0
	Engine.time_scale = 4.0
	await _gestes_outilles()
	for g in range(premiere, premiere + nombre):
		p.nouvelle_partie(g)
		for i in 3:
			await process_frame
		var poissons := _poissons()
		if poissons.is_empty():
			continue
		poissons.sort_custom(func(a, b): return absf(a.position.x - p.humain.position.x) < absf(b.position.x - p.humain.position.x))
		for poisson in poissons.slice(0, 2):
			if not is_instance_valid(poisson) or not poisson.est_interactif():
				continue
			_outiller()
			# bouton d'action au bord de l'eau, poisson à portée : on pêche, on ne boit pas
			var rive := float(poisson._eau["rive_g"])
			p.humain.annuler()
			p.humain.placer(rive - 4.0)
			poisson._nage_x = rive + 20.0
			poisson.position.x = rive + 20.0
			bouton += 1
			var vise: Node = p.monde.objet_proche(p.humain.position.x, p.humain.portee)
			# le plus proche des objets utilisables gagne (un galet au bord, par exemple), mais jamais
			# boire quand un poisson pêchable est à portée
			if vise != null and vise.def.get("action", "") != "boire":
				bouton_ok += 1
			else:
				print("    graine %d : le bouton d'action vise %s au lieu du poisson" % [g, vise.def["id"] if vise else "rien"])
			var r0 := await _pecher(g, poisson, float(poisson._eau["rive_g"]) - 80.0)
			essais += 1
			reussis += 1 if r0 else 0
			var r1 := await _pecher(g, poisson, float(poisson._eau["rive_d"]) + 80.0)
			essais += 1
			reussis += 1 if r1 else 0
	verifier(essais >= 5, "des poissons à pêcher dans au moins 5 mondes (%d)" % essais)
	verifier(reussis == essais, "harpon équipé : on pêche le poisson touché (%d/%d)" % [reussis, essais])
	verifier(bouton > 0 and bouton_ok == bouton, "au bord de l'eau, poisson à portée : le bouton d'action ne vise plus « boire » (%d/%d)" % [bouton_ok, bouton])
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)


func _outiller() -> void:
	T.etats["peche"]["etat"] = "en_apprentissage"
	if E.quantite("harpon") == 0:
		E.ajouter({"harpon": 1})
	E.equiper("harpon")


func _pecher(g: int, poisson: Node, depart: float) -> bool:
	if not is_instance_valid(poisson) or not poisson.est_interactif():
		return true
	T.etats["peche"]["etat"] = "en_apprentissage"
	E.ajouter({"harpon": 1})
	E.equiper("harpon")
	var eau: Dictionary = poisson._eau
	# on part de la terre ferme, à gauche de l'eau, et on touche le poisson
	p.humain.annuler()
	p.humain.placer(depart)
	await process_frame
	var avant: int = E.quantite("poisson_cru")
	var r: Rect2 = poisson.rect_clic()
	p.toucher_monde(r.get_center())
	var t := 0.0
	while t < 30.0 and E.quantite("poisson_cru") == avant:
		await process_frame
		t += 1.0 / 60.0
	var ok: bool = E.quantite("poisson_cru") > avant
	if not ok:
		print("    graine %d : %s en x=%d (eau %s %d–%d, %s), départ %d, humain x=%d, raison « %s »" % [g, poisson.def["id"], poisson.position.x, eau["type"], eau["rive_g"], eau["rive_d"], eau["traversee"], depart, p.humain.position.x, poisson.verifier().get("raison", "")])
	return ok


func _proche(test: Callable) -> Node:
	var meilleur: Node = null
	for o in p.monde.tous_les_objets():
		if is_instance_valid(o) and o.est_interactif() and test.call(o):
			if meilleur == null or absf(o.position.x - p.humain.position.x) < absf(meilleur.position.x - p.humain.position.x):
				meilleur = o
	return meilleur


func _gestes_outilles() -> void:
	p.nouvelle_partie(3)
	for i in 3:
		await process_frame
	T.etats["taille_silex"]["etat"] = "maitrisee"
	T.etats["peche"]["etat"] = "en_apprentissage"
	var arbre := _proche(func(o): return o.def.get("action", "") == "abattre")
	var bete := _proche(func(o): return o.def.get("action", "") == "chasser")
	verifier(arbre != null and bete != null, "un arbre et une bête à chasser dans le monde")
	if arbre == null or bete == null:
		return
	E.ajouter({"harpon": 1})
	E.equiper("harpon")
	verifier(not arbre.verifier()["ok"], "harpon en main : on n'abat pas un arbre")
	verifier(not bete.verifier()["ok"], "harpon en main : on ne chasse pas")
	E.ajouter({"biface": 1})
	E.desequiper("main")
	E.desequiper("ceinture")
	verifier(not arbre.verifier()["ok"] and arbre.verifier()["raison"] == root.get_node("Donnees").inventaire["message_outil_au_sac"], "biface au sac : il faut le prendre en main")
	E.equiper("biface")
	verifier(arbre.verifier()["ok"], "biface en main : l'arbre peut tomber")
	E.ajouter({"lance": 1})
	E.equiper("lance")
	# le petit gibier se chasse à la lance (le gros demande parfois d'autres savoirs)
	bete = _proche(func(o): return o.def.get("action", "") == "chasser" and o.verifier()["ok"])
	verifier(bete != null, "lance en main : on chasse (%s)" % (bete.def["id"] if bete else "aucune bête"))
	if bete == null:
		return
	# la lance part de la main pendant le geste
	var lances := 0
	p.humain.placer(bete.position.x - 40.0)
	p.agir_sur(bete)
	for i in 120:
		await process_frame
		for c in p.monde.get_children():
			if c.has_method("preparer") and not "def" in c:
				lances = maxi(lances, 1)
	verifier(lances > 0, "au lancer, la lance vole vers la bête")
	E.desequiper("main")
	E.desequiper("ceinture")
