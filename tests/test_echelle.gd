extends SceneTree
## Bâtiments à l'échelle (Axel, 24/12) : ce qu'on manie reste à hauteur d'homme, une maison domine un
## four, un monument domine une maison. Tailles mesurées sur les dessins (outils/echelle_batiments.py).
## Usage : godot --headless --path . -s tests/test_echelle.gd

var _echecs := 0


func verifier(ok: bool, quoi: String) -> void:
	print("  ok   " if ok else "  ÉCHEC ", quoi)
	if not ok:
		_echecs += 1


func _initialize() -> void:
	_jouer.call_deferred()


## Partie peinte du dessin, en unités.
func taille(id: String) -> Vector2:
	var e: Array = root.get_node("Donnees").emprises[id]
	return Vector2(float(e[2]) - float(e[0]), float(e[3]) - float(e[1]))


func _jouer() -> void:
	var don: Node = root.get_node("Donnees")
	var heros := 30.0
	var maisons := ["maison_torchis", "maison_briques", "voisin_maison_briques", "maison_colombages"]
	var fours := ["four_potier", "four_fondeur", "four_pain", "bas_fourneau", "foyer_pierres", "aire_taille"]
	var monuments := ["horloge", "thermes", "agora", "bains", "haut_fourneau", "haut_fourneau_coke", "atelier_machines", "filature", "pompe_a_feu"]
	for m in maisons:
		verifier(taille(m).y >= heros * 2.2, "%s : plus de deux fois la hauteur du personnage" % m)
		for f in fours:
			verifier(taille(m).x >= taille(f).x * 2.4, "%s bien plus large que %s" % [m, f])
	for f in fours:
		verifier(taille(f).y <= heros * 1.2, "%s à hauteur d'homme" % f)
	var maison := taille("maison_briques")
	for m in monuments:
		verifier(taille(m).x * taille(m).y > maison.x * maison.y * 0.65, "%s tient sa place à côté d'une maison" % m)
	for m in ["thermes", "agora", "bains"]:
		verifier(taille(m).x > maison.x * 1.2, "%s plus large qu'une maison" % m)
	verifier(taille("horloge").y >= maison.y * 1.25, "la tour d'horloge dépasse les toits")
	verifier(taille("maison_ouvriere").y >= maison.y, "la maison ouvrière, étroite mais à étage, monte au moins aussi haut que la maison de briques")
	verifier(taille("filature").y > taille("maison_ouvriere").y * 1.2 and taille("houillere").x > taille("maison_ouvriere").x, "usine et mine dominent les maisons ouvrières")
	verifier(taille("grenier").y > heros * 1.5 and taille("grenier").y < maison.y, "le grenier entre l'homme et la maison")
	# les pièces d'un chantier redonnent un dessin de la taille du bâtiment
	for id in don.chantiers:
		var c: Array = don.objets[id]["sprite"]["cadre"]
		var t: Texture2D = don.texture(don.chantiers[id]["dessin"])
		verifier(t.get_size().x >= float(c[0]) and int(t.get_size().x) % int(c[0]) == 0, "%s : cadre à la taille du dessin" % id)
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ : %d" % _echecs)
	quit(1 if _echecs else 0)
