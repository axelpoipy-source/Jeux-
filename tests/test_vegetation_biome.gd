extends SceneTree
## Végétation en accord avec le biome (demande d'Axel du 18/12) : sur plusieurs graines, chaque
## plante, arbre ou rocher posé sur la carte déclare un biome qui vaut pour la case où il pousse
## (generation.json « vegetation_biomes », « vegetation_en_plus », « vegetation_exclus » ; plantes
## de rivière admises sur les berges). Usage : godot --headless --path . -s tests/test_vegetation_biome.gd

var _fait := false


func _process(_d: float) -> bool:
	if _fait:
		return false
	_fait = true
	_verifier()
	return false


func _verifier() -> void:
	var donnees: Node = root.get_node("Donnees")
	var erreurs := 0
	var vus := 0
	var par_biome := {}
	for graine in [7, 1234]:
		var g = load("res://scripts/generateur_carte.gd").new(graine)
		var conf: Dictionary = g.conf
		for cy in range(-60, 61, 40):
			for cx in range(-60, 61, 40):
				var m: Dictionary = g.morceau(cx, cy)
				var cote: int = g.n_morceau + 3
				var i0: int = cx * g.n_morceau - 1
				var j0: int = cy * g.n_morceau - 1
				for o in m["objets"]:
					var def: Dictionary = donnees.objets.get(o["id"], {})
					var bs: Array = def.get("biomes", [])
					if bs.is_empty():
						continue
					var i := int(floor(o["pos"].x / g.case_u)) - i0
					var j := int(floor(o["pos"].y / g.case_u)) - j0
					var biome: String = m["biomes"][j * cote + i]
					var espece: String = def.get("espece", o["id"])
					var permis: Array = conf.get("vegetation_biomes", {}).get(biome, [biome]).duplicate()
					permis.append("riviere")    # berges
					if biome == conf["cote"]["id"]:
						permis.append_array(["plaine", "foret", "desert", "savane", "marais", "toundra", "collines"])
					var ok: bool = espece in conf.get("vegetation_en_plus", {}).get(biome, [])
					for b in bs:
						if b in permis:
							ok = true
					if espece in conf.get("vegetation_exclus", {}).get(biome, []):
						ok = false
					vus += 1
					par_biome[biome] = par_biome.get(biome, 0) + 1
					if not ok:
						erreurs += 1
						if erreurs <= 20:
							print("ÉCHEC graine %d : %s (%s) posé en %s" % [graine, o["id"], bs, biome])
	print("%d éléments vérifiés par biome : %s" % [vus, par_biome])
	print(("ok " if erreurs == 0 else "ÉCHEC ") + "chaque élément pousse dans un biome qui lui convient (%d hors biome)" % erreurs)
	print("RÉUSSI" if erreurs == 0 else "ÉCHOUÉ")
	quit(0 if erreurs == 0 else 1)
