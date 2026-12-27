extends SceneTree
## Le Moyen Âge complété (data/technologies/moyen_age.json, data/objets/moyen_age.json, docs/moyen-age.md) :
## savoirs dans l'ordre de l'histoire, chacun avec son bâtiment, ce que chaque bâtiment apporte à la cité,
## et la chaîne de la poudre, du salpêtre aux canons.
## Usage : godot --headless --path . -s tests/test_moyen_age.gd

const SAVOIRS := {"monastere": "moulin_eau", "chateau_fort": "charrue_lourde", "metier_pedales": "assolement_triennal",
	"charte_communale": "chateau_fort", "universite": "monastere", "cathedrale": "collier_epaule", "foires": "charte_communale",
	"poudre_noire": "universite", "hotel_dieu": "universite", "canons_de_bord": "poudre_noire"}
const EFFETS := {"monastere": ["savoir", 1.15], "universite": ["savoir", 1.3], "chateau_fort": ["defense", 1.5], "bombarde": ["defense", 1.25],
	"hotel_de_ville": ["arrivees", 1.15], "cathedrale": ["arrivees", 1.2], "halle": ["prix", 1.15]}
var E: Node
var T: Node
var D: Node
var _echecs := 0


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		_echecs += 1


func images(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_moyen_age_test.json"
	E.effacer_sauvegarde()
	_jouer.call_deferred()


func _maitriser(ids: Array) -> void:
	for id in ids:
		T.etats[id]["etat"] = "maitrisee"
	T.progression_changee.emit()


func _jouer() -> void:
	# --- l'arbre : l'ordre de l'histoire, une seule fin d'âge, l'imprimerie
	for id in SAVOIRS:
		var t: Dictionary = D.technologies_par_id[id]
		var pere: Dictionary = D.technologies_par_id[SAVOIRS[id]]
		verifier(t["prerequis"] == [SAVOIRS[id]] and int(pere["il_y_a_ans"]) >= int(t["il_y_a_ans"]), "%s suit %s, plus ancien" % [t["nom"], pere["nom"]])
	var chemin := []
	var x := "imprimerie"
	while not D.technologies_par_id[x]["prerequis"].is_empty():
		x = D.technologies_par_id[x]["prerequis"][0]
		chemin.append(x)
	verifier(SAVOIRS.keys().all(func(s): return not s in chemin), "aucun nouveau savoir n'allonge le chemin vers l'imprimerie")

	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await images(5)
	await p.nouvelle_partie(20)
	await images(5)
	var k: Node = p.monde
	var h: Node2D = p.humain
	for i in 60:
		if k.libre(h.position + Vector2(60, 0), 12.0):
			break
		h.position += Vector2(24, 0)
	k.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	E.gestion_tribu = true
	E.set_process(false)
	p.camp.set_process(false)
	_maitriser(["poterie", "ecriture", "metier_pedales", "monastere", "universite", "poudre_noire", "cathedrale", "briques", "medecine"])
	var cite: Node = k.cite
	if not cite.existe():
		cite.fonder()

	# --- ce que chaque bâtiment apporte, compté une seule fois
	for id in EFFETS:
		cite._memo.clear()
		var avant: float = cite.apport(EFFETS[id][0])
		k.placer_objet(id, h.position + Vector2(120, -90))
		k.placer_objet(id, h.position + Vector2(-120, -90))
		cite._memo.clear()
		verifier(is_equal_approx(cite.apport(EFFETS[id][0]), avant * EFFETS[id][1]), "%s : %s ×%.2f, une seule fois" % [id, EFFETS[id][0], EFFETS[id][1]])
	E.cite["savoir"] = 0.0
	cite._etudier({"scribe": 4}, 0.01)
	var avec: float = E.cite["savoir"]
	cite._memo["apport:savoir"] = 1.0
	E.cite["savoir"] = 0.0
	cite._etudier({"scribe": 4}, 0.01)
	verifier(avec > float(E.cite["savoir"]) * 1.4, "monastère et université pressent les scribes")
	var a := {"n": 40, "v": "", "milice": false, "allies": false}
	cite._memo["apport:defense"] = 1.0
	E.cite["population"] = 400.0
	var nue: float = cite.diplomatie.rapport_de_defense(a)
	cite._memo.clear()
	verifier(is_equal_approx(cite.diplomatie.rapport_de_defense(a), nue * 1.5 * 1.25), "château et bombarde défendent la cité")

	var Combat_: GDScript = load("res://scripts/combat.gd")
	var sol: RefCounted = load("res://scripts/sol_combat.gd").new(cite.carte, cite.centre(), 200.0)
	var forces := []
	for rempart in [1.0, cite.apport("defense")]:      # la même bataille, sans puis avec le château
		var b: Dictionary = Combat_.nouveau(5)
		b["rempart"] = rempart
		var c: RefCounted = Combat_.new(b, sol)
		var g := {"ty": "lance", "f": 1.0, "b": false}
		var nous: Dictionary = c.entrer(0, g, cite.centre(), 80.0)
		var eux: Dictionary = c.entrer(1, g, cite.centre() + Vector2(20, 0), 80.0)
		forces.append([c._force(nous, eux), c._force(eux, nous)])
	verifier(forces[1][0] > forces[0][0] * 1.3 and forces[1][1] < forces[0][1] * 0.8, "dans la bataille, les nôtres frappent plus fort et tiennent mieux %s" % [forces])

	# --- les ateliers : manuscrit, drap, salpêtre dans la fenêtre de leur bâtiment
	E.inventaire.clear()
	for x2 in [["monastere", {"cuir": 1, "ocre": 1}, "manuscrit", 1], ["draperie", {"fibres": 4}, "drap", 1], ["nitriere", {"herbes": 2, "argile": 1, "bois": 1}, "salpetre", 2]]:
		var o: Node = k.placer_objet(x2[0], h.position + Vector2(90, 60))
		E.ajouter(x2[1])
		o.agir(E.membres[0]["id"])
		verifier(E.quantite(x2[2]) == x2[3] and x2[1].keys().all(func(i): return E.quantite(i) == 0), "%s donne : %s" % [x2[0], x2[2]])
	E.ajouter({"salpetre": 1, "soufre": 1, "charbon_bois": 1})
	p.combiner({"salpetre": 3, "soufre": 1, "charbon_bois": 1}, true)
	verifier(E.quantite("poudre_noire") == 3, "salpêtre, soufre et charbon : de la poudre")
	verifier(int(D.recettes.filter(func(r): return r["id"] == "forger_bombarde")[0]["cout"]["poudre_noire"]) == 3, "une fournée charge la bombarde")
	var malade: Dictionary = E.membres[0]
	malade["besoins"]["sante"] = 40.0
	k.placer_objet("hotel_dieu", h.position + Vector2(-90, 60)).agir(E.membres[0]["id"])
	verifier(float(malade["besoins"]["sante"]) >= 79.0, "l'hôtel-Dieu soigne (%d)" % int(malade["besoins"]["sante"]))

	# --- rien d'introuvable : tout ce que coûtent ces recettes se ramasse, se fabrique ou s'échange
	var pistes = load("res://scripts/pistes.gd")
	verifier(not pistes.sources("soufre").is_empty(), "le soufre s'achète aux marchands")
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/recettes/moyen_age.json"))["recettes"]:
		var manque: Array = r["cout"].keys().filter(func(i): return pistes.sources(i).is_empty())
		verifier(manque.is_empty(), "%s : tout se trouve %s" % [r["nom"], manque])
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ (%d)" % _echecs)
	E.effacer_sauvegarde()
	quit(_echecs)
