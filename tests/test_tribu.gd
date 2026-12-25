extends SceneTree
## Vérifie le bilan journalier de la tribu : activation au feu de la tribu, gain quand les besoins
## du jour sont couverts, dégradation en cas de manque, puis morts une à une à zéro.
## Usage : godot --headless --path . -s tests/test_tribu.gd

var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	await process_frame
	E.nouvelle_partie(7)
	E.en_cours = false  # on pilote les journées à la main
	var t: Dictionary = E._tribu()
	var duree := float(t["duree_jour_s"])
	while E.membres.size() < 3:
		E.ajouter_membre(25.0)
	E.eau_accessible = true
	E.ajouter({"baies": 100})
	E.temps_jeu = duree * 0.5
	E._journee()
	verifier(not E.gestion_tribu, "à 3 membres sans feu de la tribu : pas encore de gestion par jour")
	E.signaler(t["evenement_camp"])
	E.etat_tribu = 40.0      # au-dessus de son palier, l'usure du jour (data/population.json) l'emporte
	E.temps_jeu = duree
	E._journee()
	verifier(E.gestion_tribu, "gestion de la tribu activée par le feu de la tribu (%d membres)" % E.membres.size())
	verifier(E.etat_tribu > 40.0, "jour comblé : l'état monte (%.0f)" % E.etat_tribu)
	verifier(E.quantite("baies") < 100, "la ration du jour est prise sur le stock")
	E.inventaire.clear()
	var avant: float = E.etat_tribu
	E.temps_jeu = duree * 2
	E._journee()
	verifier(E.etat_tribu < avant, "sans vivres : l'état se dégrade (%.0f)" % E.etat_tribu)
	var n: int = E.membres.size()
	var j := 3
	while E.etat_tribu > 0.0 and j < 20:
		E.temps_jeu = duree * j
		E._journee()
		j += 1
	verifier(E.membres.size() == n - 1, "à zéro, un seul membre meurt ce jour-là")
	E.temps_jeu = duree * j
	E._journee()
	verifier(E.membres.size() == n - 2, "puis un autre le jour suivant")
	var d: Dictionary = E.vers_dict()
	E.depuis_dict(d)
	verifier(E.gestion_tribu and E.jour == j, "état de la tribu conservé à la sauvegarde")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
