extends SceneTree
## Plus d'eau ou plus de nourriture : la vie baisse (demande d'Axel du 22/12), plus vite pour la soif,
## et cesse de baisser dès qu'on boit ou mange. Au feu de la tribu, son état baisse sans attendre l'aube.
## Usage : godot --headless --path . -s tests/test_manque.gd

var E: Node
var echecs := 0
var dits: Array = []


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


## Fait passer le temps ; « vides » : besoins tenus à zéro, les autres pleins (sauf la santé).
func avancer(m: Dictionary, secondes: float, vides: Array) -> float:
	var t := 0.0
	while t < secondes and E.membres.has(m):
		for b in ["eau", "nourriture", "sommeil"]:
			m["besoins"][b] = 0.0 if b in vides else 100.0
		E._process(0.25)
		t += 0.25
	return t


func _initialize() -> void:
	E = root.get_node("Etat")
	await process_frame
	E.message.connect(func(t): dits.append(t))
	var durees := {}
	for id in ["eau", "nourriture"]:
		E.nouvelle_partie(7)
		dits.clear()
		var m: Dictionary = E.membres[0]
		avancer(m, 20.0, [id])
		var s: float = m["besoins"]["sante"]
		verifier(s < 95.0 and s > 50.0, "%s à zéro : la vie baisse, avec le temps de réagir (%.0f après 20 s)" % [id, s])
		verifier(E.manques(m) == [id], "le manque de %s est montré" % id)
		verifier(dits.filter(func(t): return "meurt de" in str(t)).size() == 1, "et dit une seule fois")
		E.rechauffe_membres[int(m["id"])] = {"besoin": "sante", "par_s": 0.8}
		avancer(m, 5.0, [id])
		verifier(m["besoins"]["sante"] < s, "le feu ne nourrit pas : la vie baisse encore")
		E.rechauffe_membres.clear()
		s = m["besoins"]["sante"]
		avancer(m, 10.0, [])
		verifier(m["besoins"]["sante"] > s and E.manques(m).is_empty(), "comblé : la vie remonte")
		m["besoins"]["sante"] = 100.0
		var fins: Array = []
		var noter := func(f): fins.append(f)
		E.mort.connect(noter)
		durees[id] = avancer(m, 1000.0, [id])
		E.mort.disconnect(noter)
		verifier(fins == [root.get_node("Donnees").besoin(id)["mort"]], "sans rien faire : %s (%.0f s)" % [fins, durees[id]])
	verifier(durees["eau"] >= 60.0 and durees["eau"] < durees["nourriture"], "la soif tue plus vite que la faim")

	# au feu de la tribu
	var t: Dictionary = E._tribu()
	var jour := float(t["duree_jour_s"])
	var pertes := {}
	for id in ["eau", "nourriture"]:
		E.nouvelle_partie(7)
		E.fixer_tribu()
		E.eau_accessible = id != "eau"
		if id == "eau":
			E.ajouter({"baies": 50})
		var e0: float = E.etat_tribu
		for k in 60:
			E._process(1.0)
		pertes[id] = e0 - E.etat_tribu
		verifier(pertes[id] > 3.0 and E.manques_tribu() == [id], "tribu sans %s : son état baisse avant l'aube (-%.1f en 1 min)" % [id, pertes[id]])
		if id == "nourriture":
			while E.jour == 0:
				E._process(1.0)
			verifier(absf(e0 - E.etat_tribu - float(t["perte_manque_total"])) < 1.0, "l'aube ne compte pas le manque deux fois (-%.0f)" % (e0 - E.etat_tribu))
			E.ajouter({"baies": 1})
			var e1: float = E.etat_tribu
			E._process(1.0)
			verifier(E.etat_tribu == e1, "des vivres au sac : la chute s'arrête")
	verifier(pertes["eau"] > pertes["nourriture"], "la soif use la tribu plus vite que la faim")
	E.eau_accessible = false
	E.camp_effets = {"eau_potable": true}
	verifier(not "eau" in E.manques_tribu(), "un puits au camp suffit")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
