extends SceneTree
## Premier et second plan du décor (demande d'Axel du 22/12 : « les pierres toujours derrière les
## arbres ou les buissons », sans vider le paysage) et voisinage du froid et du désert (retour du
## critique). Compte, sur plusieurs mondes et tous leurs biomes, les pierres posées par-dessus une
## plante et les gros éléments encastrés, d'un morceau de carte à l'autre compris.
## Usage : godot --headless --path . -s tests/test_plans.gd [-- compter]   (compter : chiffres sans rangement)

const GRAINES := [1, 3, 5, 8, 12]
const BIOMES := ["plaine", "foret", "marais", "desert", "savane", "toundra", "montagne", "collines"]
var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _initialize() -> void:
	await process_frame
	var carte: Dictionary = root.get_node("Donnees").carte
	var etat := root.get_node("Etat")
	verifier(etat.version_monde == etat.VERSION_MONDE, "un monde neuf suit les règles du jour")
	if "compter" in OS.get_cmdline_user_args():
		var plans: Dictionary = carte["plans"]
		for version in [1, 2]:
			etat.version_monde = version
			for range_ in [false, true]:
				# sans « troncs », « pierres » ni glissement : le semis tel quel
				carte["_sans_rangement"] = not range_
				print("version %d %s : %s" % [version, "rangé" if range_ else "brut", _compter()])
		carte.erase("_sans_rangement")
		quit()
		return
	var c := _compter()
	print(c)
	verifier(c["pierres"] > 300 and c["arbres"] > 600 and c["herbes"] > 1500, "un paysage fourni")
	verifier(c["sur_plante"] <= c["pierres"] / 50, "les pierres restent derrière les arbres et les buissons (%d par-dessus, sur %d)" % [c["sur_plante"], c["pierres"]])
	verifier(c["encastres"] <= (c["pierres"] + c["arbres"]) / 50, "troncs et rochers ne s'encastrent pas (%d, sur %d)" % [c["encastres"], c["pierres"] + c["arbres"]])
	verifier(c["herbe_sous_arbre"] > 200, "l'herbe pousse sous les arbres et contre les rochers (%d)" % c["herbe_sous_arbre"])
	_froid_et_desert()
	# une partie d'avant garde son monde
	etat.version_monde = 1
	var v1 = load("res://scripts/generateur_carte.gd").new(3)
	verifier(v1._ceinture.is_empty() and v1._climats.size() == carte["biomes"].filter(func(b): return int(b.get("depuis_version", 1)) == 1).size(), "une partie plus ancienne garde ses climats")
	etat.version_monde = etat.VERSION_MONDE
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


## Un carré de 2 x 2 morceaux par biome et par monde.
func _compter() -> Dictionary:
	var c := {"arbres": 0, "herbes": 0, "buissons": 0, "pierres": 0, "sur_plante": 0, "encastres": 0, "herbe_sous_arbre": 0, "ms": 0}
	for g in GRAINES:
		var gen = load("res://scripts/generateur_carte.gd").new(g)
		for b in BIOMES:
			var m := _morceau_du_biome(gen, b)
			if m.x > 9999:
				continue
			var tous: Array = []
			var t0 := Time.get_ticks_msec()
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				tous.append_array(gen.morceau(m.x + d.x, m.y + d.y)["objets"])
			c["ms"] += Time.get_ticks_msec() - t0
			var pierres: Array = []
			var gros: Array = []
			var plantes: Array = []
			var herbes: Array = []
			for o in tous:
				match gen._plan_de(o["id"]):
					gen.PIERRE:
						pierres.append(o)
						gros.append(o)
					gen.TRONC:
						plantes.append(o)
						gros.append(o)
						c["arbres"] += 1
					gen.PLANTE:
						plantes.append(o)
						c["buissons"] += 1
					gen.HERBE:
						herbes.append(o)
			c["pierres"] += pierres.size()
			c["herbes"] += herbes.size()
			for p in pierres:
				for q in plantes:
					if absf(p["pos"].x - q["pos"].x) < 120.0 and gen.pierre_sur_plante(p["id"], p["pos"], q):
						c["sur_plante"] += 1
						break
			for i in gros.size():
				for j in range(i + 1, gros.size()):
					if absf(gros[i]["pos"].x - gros[j]["pos"].x) < 90.0 and gen.encastres(gros[i], gros[j]):
						c["encastres"] += 1
			for h in herbes:
				for q in gros:
					if gen.boite(q["id"], q["pos"]).has_point(h["pos"]):
						c["herbe_sous_arbre"] += 1
						break
	return c


func _morceau_du_biome(gen, b: String) -> Vector2i:
	for r in range(2, 24, 2):
		for a in 4 * r:
			var m := Vector2i(Vector2.from_angle(TAU * a / (4.0 * r)) * r)
			var bon := true
			for d in [Vector2i(12, 12), Vector2i(36, 12), Vector2i(12, 36), Vector2i(36, 36)]:
				if gen.sommet_brut(m.x * 24 + d.x, m.y * 24 + d.y)[1] != b:
					bon = false
					break
			if bon:
				return m
	return Vector2i(10000, 0)


## Aucun désert à moins de 16 cases d'une montagne, d'une terre gelée ou de la neige.
func _froid_et_desert() -> void:
	for g in GRAINES:
		var gen = load("res://scripts/generateur_carte.gd").new(g)
		var deserts := 0
		var fautes := 0
		for y in range(-660, 660, 12):
			for x in range(-660, 660, 12):
				if gen.sommet_brut(x, y)[1] != "desert":
					continue
				deserts += 1
				for a in 12:
					for r in [6.0, 11.0, 16.0]:
						var s: Array = gen.sommet_brut(x + roundi(cos(TAU * a / 12.0) * r), y + roundi(sin(TAU * a / 12.0) * r))
						if s[1] in ["montagne", "toundra"]:
							fautes += 1
		verifier(deserts > 20 and fautes == 0, "monde %d : le froid ne touche pas le désert (%d points de désert)" % [g, deserts])
