extends SceneTree
## Monde sans fin et franchissement de l'eau, joués dans une vraie partie :
## un lac arrête la marche puis se traverse en radeau, une rivière profonde se franchit après
## avoir jeté un pont (qui survit à la sauvegarde), la mer demande la pirogue, et marcher vers
## le bout du monde chargé fait naître le continent suivant.
## Usage : godot --headless --path . -s tests/test_eau.gd -- [graine]

var p: Node
var E: Node
var T: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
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


## Fait marcher le membre sélectionné vers x (comme un doigt posé) pendant au plus s secondes de jeu.
func marcher(x: float, s: float) -> void:
	var h: Node = p.humain
	var immobile := 0
	var avant: float = h.position.x
	for i in int(s * 60.0):
		h.aller_vers(x)
		await process_frame
		if abs(h.position.x - x) < 2.0:
			break
		immobile = immobile + 1 if abs(h.position.x - avant) < 0.01 else 0
		avant = h.position.x
		if immobile > 30:
			break


## Cherche une étendue d'eau d'un type donné, en générant d'autres continents au besoin.
func trouver(type: String) -> Dictionary:
	for essai in 8:
		var meilleur := {}
		for e in p.monde.desc["eaux"]:
			if e["type"] == type and (meilleur.is_empty() or abs(float(e["x0"]) - p.humain.position.x) < abs(float(meilleur["x0"]) - p.humain.position.x)):
				meilleur = e
		if not meilleur.is_empty():
			return meilleur
		p.monde.etendre(1 if essai % 2 == 0 else -1)
	return {}


func _sans_predateurs() -> void:
	for o in p.monde.objets.duplicate():
		if is_instance_valid(o) and o.def.get("comportement", {}).has("predateur"):
			p.monde.objets.erase(o)
			o.free()


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	var graine := int(args[0]) if args.size() > 0 else 7
	await attendre(3)
	await p.nouvelle_partie(graine)
	await attendre(3)
	Engine.time_scale = 8.0
	print("Graine %d" % graine)
	var m: Node = p.monde
	var h: Node = p.humain
	verifier(m.desc["k_min"] == -1 and m.desc["k_max"] == 1, "trois continents générés au départ (%d..%d)" % [m.desc["k_min"], m.desc["k_max"]])

	# --- lac : arrêt au bord, puis traversée en radeau
	var lac := trouver("lac")
	verifier(not lac.is_empty(), "un lac existe sur les continents générés")
	if not lac.is_empty():
		_sans_predateurs()
		h.placer(float(lac["rive_g"]) - 40.0)
		await marcher(float(lac["rive_d"]) + 40.0, 12.0)
		verifier(h.position.x <= float(lac["rive_g"]), "sans embarcation, on s'arrête au bord du lac (x=%d, rive %d)" % [h.position.x, lac["rive_g"]])
		verifier(T.etat("radeau") != "cachee", "buter sur le lac éclaire le radeau")
		E.ajouter({"radeau": 1})
		var milieu := (float(lac["rive_g"]) + float(lac["rive_d"])) / 2.0
		await marcher(milieu, 20.0)
		verifier(m.embarcation_a(h.position.x) == "radeau", "au milieu du lac, on est sur le radeau")
		verifier(abs(h.position.y - float(lac["surface"])) <= 2.0, "le radeau flotte à la surface")
		await marcher(float(lac["rive_d"]) + 40.0, 20.0)
		verifier(h.position.x > float(lac["rive_d"]), "avec un radeau, on traverse le lac")
		E.retirer({"radeau": 1})

	# --- rivière profonde : pont de rondins
	var riv := trouver("riviere")
	verifier(not riv.is_empty(), "une rivière profonde existe")
	if not riv.is_empty():
		_sans_predateurs()
		h.placer(float(riv["rive_g"]) - 30.0)
		await marcher(float(riv["rive_d"]) + 30.0, 12.0)
		verifier(h.position.x <= float(riv["rive_g"]), "sans pont, la rivière profonde arrête la marche")
		verifier(T.etat("pont_rondins") != "cachee", "buter sur la rivière éclaire le pont de rondins")
		T.etats["pont_rondins"]["etat"] = "en_apprentissage"
		T.etats["pont_rondins"]["progression"] = {"construire_pont": 0}
		E.ajouter({"bois": 8})
		for r in root.get_node("Donnees").recettes:
			if r["id"] == "construire_pont":
				verifier(p.verifier_recette(r)["ok"], "au bord de la rivière, on peut jeter un pont")
				p.combiner(r["cout"])
		await attendre(2)
		while h.occupe():
			await process_frame
		p.hud.fermer_panneau()   # la fiche de savoir du pont s'est ouverte (et a mis le jeu en pause)
		verifier(m.ponts.has(riv["id"]), "le pont est posé")
		verifier(int(T.etats["pont_rondins"]["progression"].get("construire_pont", 0)) >= 1 or T.etat("pont_rondins") == "maitrisee", "l'objectif du pont avance")
		var mil := (float(riv["rive_g"]) + float(riv["rive_d"])) / 2.0
		await marcher(mil, 10.0)
		verifier(h.position.y < float(riv["surface"]), "sur le pont, on marche au-dessus de l'eau")
		await marcher(float(riv["rive_d"]) + 30.0, 12.0)
		verifier(h.position.x > float(riv["rive_d"]), "le pont permet de traverser")
		p.sauvegarder()
		await p.charger()
		await attendre(3)
		verifier(p.monde.ponts.has(riv["id"]), "le pont survit à la sauvegarde")
		m = p.monde
		h = p.humain

	# --- mer : le radeau ne suffit pas, la pirogue si ; le continent suivant naît en route
	var k_max: int = m.desc["k_max"]
	var mer := {}
	for e in m.desc["eaux"]:
		if e["type"] == "mer" and float(e["x1"]) >= GenerateurMonde.x_max(m.desc) - 1.0:
			mer = e
	verifier(not mer.is_empty(), "l'océan borde l'est du monde chargé")
	_sans_predateurs()
	h.placer(float(mer["rive_g"]) - 30.0)
	E.ajouter({"radeau": 1})
	await marcher(float(mer["rive_g"]) + 200.0, 10.0)
	verifier(h.position.x <= float(mer["rive_g"]), "le radeau ne tient pas la mer")
	verifier(T.etat("pirogue") != "cachee", "buter sur la mer éclaire la pirogue")
	E.ajouter({"pirogue": 1})
	await marcher(float(mer["x1"]) + 400.0, 120.0)
	verifier(m.embarcation_a(float(mer["x1"]) - 100.0) == "pirogue", "en mer, on navigue en pirogue")
	verifier(int(m.desc["k_max"]) > k_max, "le continent suivant est généré à l'approche (%d → %d)" % [k_max, m.desc["k_max"]])
	verifier(h.position.x > float(mer["x1"]), "on débarque sur l'autre continent (x=%d)" % h.position.x)
	verifier(m.hauteur_sol(h.position.x) < float(mer["surface"]), "on a pied sur la terre ferme")

	# --- déterminisme : un continent généré en route est celui que donne la graine
	var d := root.get_node("Donnees")
	var t := GenerateurMonde.troncon(graine, int(m.desc["k_max"]), d)
	var segs: Array = m.desc["segments"].slice(m.desc["segments"].size() - t["segments"].size())
	verifier(segs == t["segments"], "le continent généré en route est le même que celui de la graine")

	# --- boire : au bord de l'eau douce, jamais à la mer (salée)
	var douces := 0
	var sans_boire := 0
	for e in m.desc["eaux"]:
		if e["type"] == "mer":
			continue
		douces += 1
		var trouve := false
		for o in m.objets:
			if is_instance_valid(o) and o.def["id"] == "point_eau" and o.position.x >= float(e["rive_g"]) and o.position.x <= float(e["rive_d"]):
				trouve = true
		if not trouve:
			sans_boire += 1
	verifier(douces > 0 and sans_boire == 0, "on peut boire au bord de chaque rivière, gué, mare et lac (%d eaux)" % douces)
	var sel: Node = null
	for o in m.objets:
		if is_instance_valid(o) and o.def["id"] == "eau_mer":
			sel = o
	verifier(sel != null and not sel.verifier()["ok"], "l'eau de mer est salée : on ne peut pas la boire")
	if sel:
		p.agir_sur(sel)
		verifier(E.astuces_vues.has("eau_salee"), "essayer de boire la mer débloque l'astuce « L'eau de mer »")

	print("Monde et eau : %d échec(s)" % echecs)
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ")
	E.effacer_sauvegarde()
	quit(1 if echecs > 0 else 0)
