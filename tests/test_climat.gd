extends SceneTree
## Vérifie le climat et les vêtements : la chaleur du désert assèche plus vite, le vêtement
## léger protège, le froid creuse la faim, l'exposition éclaire la recherche correspondante,
## et le vêtement porté se voit (tenue choisie selon le stock et le climat).
## Usage : godot --headless --path . -s tests/test_climat.gd

var E: Node
var T: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func baisse(id_besoin: String, secondes: float) -> float:
	var m: Dictionary = E.membres[0]
	m["besoins"][id_besoin] = 100.0
	for i in int(secondes * 10):
		E._process(0.1)
	return 100.0 - float(m["besoins"][id_besoin])


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	await process_frame
	E.nouvelle_partie(7)
	T.reinitialiser()
	var id: int = int(E.membres[0]["id"])
	E.climat_membres[id] = {}
	var normale := baisse("eau", 5.0)
	E.climat_membres[id] = {"chaleur": 2}
	var chaud := baisse("eau", 5.0)
	verifier(chaud > normale * 1.5, "au désert, l'eau baisse plus vite (%.1f contre %.1f)" % [chaud, normale])
	verifier(T.idee("vetements_legers"), "la chaleur éclaire la recherche des vêtements légers")
	verifier(E.vetement_porte(E.membres[0]) == "", "sans vêtement, on porte le pagne")
	E.ajouter({"vetement_leger": 1})
	verifier(E.vetement_porte(E.membres[0]) == "vetement_leger", "le vêtement léger se voit sur le membre")
	var vetu := baisse("eau", 5.0)
	verifier(abs(vetu - normale) < 0.01, "vêtu léger, la chaleur ne coûte plus rien")
	E.climat_membres[id] = {"froid": 1}
	var n0 := baisse("nourriture", 5.0)
	E.climat_membres[id] = {}
	var n1 := baisse("nourriture", 5.0)
	verifier(n0 > n1, "en altitude, le froid creuse la faim")
	verifier(T.idee("cape_fourrure"), "le froid éclaire la cape de fourrure")
	# la cape (froid 1) ne suffit pas au grand froid ; la fourrure cousue (froid 2), si
	E.ajouter({"cape_fourrure": 1})
	E.climat_membres[id] = {"froid": 2}
	verifier(E.vetement_porte(E.membres[0]) == "cape_fourrure", "au froid, on jette la cape sur les épaules")
	verifier(E.exposition(E.membres[0], "froid") == 1, "sous la cape, le grand froid mord encore un peu")
	E.ajouter({"vetement_chaud": 1})
	verifier(E.vetement_porte(E.membres[0]) == "vetement_chaud", "au froid, le vêtement qu'on vient de coudre s'enfile")
	verifier(E.exposition(E.membres[0], "froid") == 0, "en fourrure cousue, le grand froid ne passe plus")
	E.climat_membres[id] = {"froid": 3}
	verifier(E.exposition(E.membres[0], "froid") == 0, "la cape sur la fourrure : les protections s'ajoutent")
	E.climat_membres[id] = {"chaleur": 2}
	verifier(E.vetement_conseille() == "vetement_leger" and E.exposition(E.membres[0], "chaleur") == 2, "à la chaleur, c'est au joueur de se changer")
	E.porter("vetement_leger")
	verifier(E.vetement_porte(E.membres[0]) == "vetement_leger" and E.exposition(E.membres[0], "chaleur") == 0, "il remet le vêtement léger")
	E.porter("vetement_chaud")
	# chaque variante de la tribu a une feuille par tenue
	var pop: Dictionary = root.get_node("Donnees").population
	for v in pop["variantes"] + [pop["variante_enfant"]]:
		verifier(v is Dictionary and v.has("tenues"), "chaque personne (héros compris) change de tenue")
		if v is Dictionary and v.has("tenues"):
			for cle in ["", "cape_fourrure", "vetement_chaud", "vetement_leger"]:
				verifier(v["tenues"].has(cle) and ResourceLoader.exists("res://assets/" + v["tenues"][cle]["feuille"]),
					"tenue « %s » dessinée" % cle)
	E.climat_membres[id] = {"froid": 1}
	var n2 := baisse("nourriture", 5.0)
	verifier(abs(n2 - n1) < 0.01, "vêtu chaud, le froid ne coûte plus rien")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
