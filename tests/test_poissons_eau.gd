extends SceneTree
## Aucun poisson sur la terre ferme (Axel, 22/12) : sur plusieurs graines, tous les poissons nés
## autour des rives sont dans l'eau de tout leur corps, et y restent après avoir nagé un moment.
## Vérifie aussi que les oiseaux restent petits à côté de l'homme (même jour : « trop gros »).
## Usage : godot --headless --path . -s tests/test_poissons_eau.gd

const GRAINES := [7, 21, 99, 1234]
const PAS := 0.1            # secondes simulées d'un coup
const DUREE := 60.0         # secondes de nage par poisson

var ok := true
var D: Node


func _initialize() -> void:
	D = root.get_node("Donnees")
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_poissons_eau_test.json"
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		ok = false


func _jouer() -> void:
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await process_frame
	var total := 0
	var nes_a_terre := 0
	var sortis := 0
	var chemin := 0.0
	for g in GRAINES:
		p.nouvelle_partie(g)
		for _i in 20:
			await process_frame
		var monde: Node = p.monde
		var n: int = monde.gen.n_morceau
		var vus := 0
		for cy in range(-4, 5):
			for cx in range(-4, 5):
				for o in monde.gen.morceau(cx, cy)["objets"]:
					if not D.objets.get(o["id"], {}).has("aquatique"):
						continue
					vus += 1
					var f: Node = monde._creer(o["id"], o["cle"], o["pos"])
					if not f.dans_l_eau_entier(f.position):
						nes_a_terre += 1
						f.free()
						continue
					var sorti := false
					var t := 0.0
					while t < DUREE:
						var avant: Vector2 = f.position
						f._nager(PAS)
						chemin += avant.distance_to(f.position)
						sorti = sorti or not f.dans_l_eau_entier(f.position)
						t += PAS
					sortis += int(sorti)
					f.free()
		print("  graine %d : %d poissons" % [g, vus])
		total += vus
	verifier(total >= 100, "il y a toujours du poisson à pêcher : %d" % total)
	verifier(nes_a_terre == 0, "aucun poisson ne naît sur la terre : %d" % nes_a_terre)
	verifier(sortis == 0, "aucun poisson ne sort de l'eau en nageant : %d" % sortis)
	verifier(chemin / maxi(1, total) > 60.0, "les poissons nagent vraiment : %.0f px par minute" % (chemin / maxi(1, total)))
	_oiseaux()
	print("RÉUSSI" if ok else "ÉCHOUÉ")
	quit(0 if ok else 1)


## Hauteur du cadre d'un oiseau (toutes ses poses, ailes levées comprises), comparée à celle de l'homme (30 unités).
func _oiseaux() -> void:
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		if d.get("comportement", {}).has("voler") or not d.get("comportement", {}).get("craintif", {}).get("envol", false) or not d["sprite"]["animations"].has("vol"):
			continue
		var h := float(d["sprite"]["cadre"][1])
		verifier(h <= 22.0, "%s : cadre de %d unités, l'homme en fait 30" % [id, int(h)])
