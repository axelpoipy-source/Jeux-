extends SceneTree
## Tout ce qui est posé sur la carte est cohérent avec son milieu (demandes d'Axel du 18/12) :
## - chaque plante, arbre ou rocher déclare un biome qui vaut pour la case où il pousse
##   (generation.json « vegetation_biomes », « vegetation_en_plus », « vegetation_exclus » ;
##   plantes de rivière admises sur les berges) ;
## - géologie : une roche d'une famille (calcaire, granite, grès, basalte) est sur son socle, et une
##   province ne mélange pas deux familles ; le silex au sol est sur un socle qui en contient ou au
##   bord de la mer (generation.json « geologie_carte ») ;
## - chaque bête est posée dans le biome de sa case, et seulement dans un biome où une règle la met.
## Usage : godot --headless --path . -s tests/test_vegetation_biome.gd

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
	var regles_bete := {}
	for r in donnees.peuplement:
		for e in r.get("objets", []):
			if e.has("id"):
				for id in [e["id"], str(donnees.objets.get(e["id"], {}).get("cousin", {}).get("id", ""))]:      # le mouflon vit où vit le bouquetin
					regles_bete[id] = regles_bete.get(id, []) + r.get("biomes", [])
	var roches := 0
	var betes := 0
	for graine in [7, 1234]:
		var g = load("res://scripts/generateur_carte.gd").new(graine)
		var conf: Dictionary = g.conf
		for cy in range(-60, 61, 40):
			for cx in range(-60, 61, 40):
				var m: Dictionary = g.morceau(cx, cy)
				var cote: int = g.n_morceau + 3
				var i0: int = cx * g.n_morceau - 1
				var j0: int = cy * g.n_morceau - 1
				var geo: Dictionary = conf.get("geologie_carte", {})
				for o in m["objets"]:
					var def: Dictionary = donnees.objets.get(o["id"], {})
					var bs: Array = def.get("biomes", [])
					var i := int(floor(o["pos"].x / g.case_u)) - i0
					var j := int(floor(o["pos"].y / g.case_u)) - j0
					var biome: String = m["biomes"][j * cote + i]
					var espece: String = def.get("espece", o["id"])
					# géologie : la famille de la roche est celle du socle de sa province
					var ci := int(floor(o["pos"].x / g.case_u))
					var cj := int(floor(o["pos"].y / g.case_u))
					for f in geo.get("roches", {}):
						if espece in geo["roches"][f]:
							roches += 1
							var socle: String = g.socle_a(ci, cj, biome)
							if socle != "" and socle != f:
								# la zone peut tenir à cheval sur deux provinces : on accepte le socle d'une case voisine de la zone
								var voisin := false
								for dz in [Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, -8), Vector2i(0, 8)]:
									if g.socle_a(ci + dz.x, cj + dz.y, biome) == f:
										voisin = true
								if not voisin:
									erreurs += 1
									if erreurs <= 20:
										print("ÉCHEC graine %d : roche %s (%s) sur un socle %s" % [graine, o["id"], f, socle])
					if espece in geo.get("silex", {}).get("especes", []):
						var sc: String = g.socle_a(ci, cj, biome)
						if not (sc in geo["silex"]["socles"]) and biome != conf["cote"]["id"] and sc != "":
							var proche := false
							for dz in [Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, -8), Vector2i(0, 8)]:
								if g.socle_a(ci + dz.x, cj + dz.y, biome) in geo["silex"]["socles"]:
									proche = true
							if not proche:
								erreurs += 1
								print("ÉCHEC graine %d : silex sur un socle %s (%s)" % [graine, sc, biome])
					# bêtes : dans le biome de leur case et dans un biome où une règle les met
					if def.has("comportement") and o.has("biome"):
						betes += 1
						if o["biome"] != biome and biome != conf["cote"]["id"] or not (o["biome"] in regles_bete.get(o["id"], [])):
							erreurs += 1
							print("ÉCHEC graine %d : bête %s posée en %s (case %s)" % [graine, o["id"], o["biome"], biome])
					if bs.is_empty():
						continue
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
	print("%d plantes et rochers vérifiés par biome : %s ; %d roches sur leur socle ; %d bêtes" % [vus, par_biome, roches, betes])
	print(("ok " if erreurs == 0 else "ÉCHEC ") + "chaque élément pousse dans un biome qui lui convient (%d hors biome)" % erreurs)
	print("RÉUSSI" if erreurs == 0 else "ÉCHOUÉ")
	quit(0 if erreurs == 0 else 1)
