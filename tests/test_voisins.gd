extends SceneTree
## Rien n'est posé l'un sur l'autre (demande d'Axel) : sur de nombreuses graines et plusieurs
## continents, vérifie que
##  - deux éléments identiques ne se touchent jamais (cadres entiers + « ecart_identiques_px ») ;
##  - les parties pleines de deux éléments encombrants ne se chevauchent pas ;
##  - plusieurs éléments identiques existent quand même dans le monde (pas d'appauvrissement).
## Usage : godot --headless --path . -s tests/test_voisins.gd -- [premiere_graine] [nombre]

var echecs := 0


func verifier(cond: bool, quoi: String) -> void:
	if cond:
		print("  ok   " + quoi)
	else:
		echecs += 1
		print("  ÉCHEC " + quoi)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var premiere := int(args[0]) if args.size() > 0 else 1
	var nombre := int(args[1]) if args.size() > 1 else 40
	var d = load("res://scripts/donnees.gd").new()
	d.charger()
	var conf: Dictionary = d.generation["espacement"]
	var marge := float(conf["ecart_identiques_px"])
	var ecart := float(conf["ecart_min_px"])
	var largeur_min := float(conf["largeur_min_px"])
	var identiques := []
	var chevauchements := []
	var repetes := 0
	var troncons := 0
	for g in range(premiere, premiere + nombre):
		for k in [0, 1, -1]:
			var t := GenerateurMonde.troncon(g, k, d)
			troncons += 1
			var immobiles := []
			for o in t["objets"]:
				if not GenerateurMonde._mobile(d.objets[o["id"]]):
					immobiles.append(o)
			immobiles.sort_custom(func(a, b): return a["x"] < b["x"])
			var vus := {}
			for i in immobiles.size():
				var a: Dictionary = immobiles[i]
				var da: Dictionary = d.objets[a["id"]]
				var wa := float(da["sprite"]["cadre"][0])
				vus[a["id"]] = vus.get(a["id"], 0) + 1
				for j in range(i + 1, immobiles.size()):
					var b: Dictionary = immobiles[j]
					var dx := float(b["x"]) - float(a["x"])
					if dx > GenerateurMonde.PORTEE_MAX:
						break
					var db: Dictionary = d.objets[b["id"]]
					var wb := float(db["sprite"]["cadre"][0])
					if a["id"] == b["id"] and dx < wa + marge:
						identiques.append("graine %d k %d : %s en x=%d et x=%d" % [g, k, a["id"], a["x"], b["x"]])
					if wa >= largeur_min and wb >= largeur_min:
						var pleins := wa * 0.5 * GenerateurMonde.assise(da) + wb * 0.5 * GenerateurMonde.assise(db) + ecart
						if dx < pleins:
							chevauchements.append("graine %d k %d : %s (x=%d) sur %s (x=%d)" % [g, k, a["id"], a["x"], b["id"], b["x"]])
			for id in vus:
				if vus[id] > 1:
					repetes += 1
	print("%d tronçons vérifiés" % troncons)
	for e in identiques.slice(0, 5):
		print("    " + e)
	verifier(identiques.is_empty(), "aucun élément identique côte à côte (%d cas)" % identiques.size())
	for e in chevauchements.slice(0, 5):
		print("    " + e)
	verifier(chevauchements.is_empty(), "aucun élément encombrant posé sur un autre (%d cas)" % chevauchements.size())
	verifier(repetes > troncons, "des éléments identiques existent encore, à distance (%d)" % repetes)
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
