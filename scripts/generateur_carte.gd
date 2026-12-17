class_name GenerateurCarte
extends RefCounted
## Carte vue de dessus : tout découle de la graine. Chaque sommet de la grille (i, j) reçoit un
## terrain et un biome, tirés de bruits FastNoiseLite (altitude, température, humidité, rivières,
## lacs) selon les seuils de data/carte/generation.json. Les morceaux de carte sont générés à la
## demande, dans n'importe quel ordre : un sommet donne toujours le même résultat.

var graine := 0
var conf: Dictionary
var case_u := 16.0
var n_morceau := 24
var terrains: Array = []           # définitions, dans l'ordre d'empilement
var index_terrain: Dictionary = {} # id -> rang
var _bruits: Dictionary = {}
const CODES_EAU := {"": 0, "douce": 1, "mer": 2, "riviere": 3}


func _init(g: int) -> void:
	graine = g
	conf = Donnees.carte
	case_u = float(conf.get("taille_case", 16))
	n_morceau = int(conf.get("morceau_cases", 24))
	terrains = conf.get("terrains", [])
	for k in terrains.size():
		index_terrain[terrains[k]["id"]] = k
	var b: Dictionary = conf.get("bruits", {})
	for nom in b:
		if typeof(b[nom]) != TYPE_DICTIONARY:
			continue
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = hash([graine, nom]) & 0x7fffffff
		n.frequency = float(b[nom].get("frequence", 0.01))
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = int(b[nom].get("octaves", 2))
		_bruits[nom] = n


func _b(nom: String, x: float, y: float) -> float:
	return _bruits[nom].get_noise_2d(x, y)


## Biome et terrain « bruts » d'un sommet (sans les berges). Renvoie [rang du terrain, biome, eau].
## eau : "" (terre), "douce" (lac), "riviere" (eau douce que l'on passe à gué) ou "mer".
func sommet_brut(i: int, j: int) -> Array:
	var x := i * case_u
	var y := j * case_u
	var bconf: Dictionary = conf["bruits"]
	var alt: Dictionary = conf["altitudes"]
	var m := _b("melange", x, y) * float(bconf["melange"].get("amplitude", 0.1))
	# l'altitude est étirée (le bruit fractal reste le plus souvent entre -0,6 et 0,6)
	var a := _b("altitude", x, y) * float(conf["altitudes"].get("etirement", 1.3)) + m * 0.5
	if a < float(alt["mer_profonde"]):
		return [index_terrain["eau_profonde"], "mer", "mer"]
	if a < float(alt["mer"]):
		return [index_terrain["eau"], "mer", "mer"]
	var r: Dictionary = bconf["riviere"]
	if a < float(r["altitude_max"]) and absf(_b("riviere", x, y)) < float(r["largeur"]):
		return [index_terrain["eau"], "riviere", "riviere"]
	if a < float(alt["collines"]) and _b("lac", x, y) > float(bconf["lac"]["seuil"]):
		return [index_terrain["eau"], "lac", "douce"]
	var mo: Dictionary = conf["montagne"]
	if a > float(alt["neige"]):
		return [index_terrain[mo["neige"]], "montagne", ""]
	if a > float(alt["montagne"]):
		return [index_terrain[mo["terrain"]], "montagne", ""]
	var t := _b("temperature", x, y) * 1.8 + m - maxf(0.0, a) * 0.6   # il fait plus froid en altitude
	var h := _b("humidite", x, y) * 1.8 + m
	var biome: Dictionary = biome_climat(t, h)
	if a > float(alt["collines"]) and biome["id"] in ["plaine", "foret"]:
		return [index_terrain[biome["terrain"]], conf["collines"]["id"], ""]
	return [index_terrain[biome["terrain"]], biome["id"], ""]


func biome_climat(t: float, h: float) -> Dictionary:
	for b in conf["biomes"]:
		if t >= float(b["temperature"][0]) and t <= float(b["temperature"][1]) \
				and h >= float(b["humidite"][0]) and h <= float(b["humidite"][1]):
			return b
	return conf["biomes"][-1]


func biome_def(id: String) -> Dictionary:
	for b in conf["biomes"]:
		if b["id"] == id:
			return b
	if id == conf["montagne"]["id"]:
		return conf["montagne"]
	return conf["collines"]


## Génère un morceau de carte (cx, cy) : terrains des sommets (avec une marge d'un sommet), biomes,
## berges, et la liste des objets à poser. Le résultat ne dépend que de la graine et de (cx, cy).
func morceau(cx: int, cy: int) -> Dictionary:
	var n := n_morceau
	var i0 := cx * n - 1
	var j0 := cy * n - 1
	var cote := n + 3          # sommets de i0 à i0 + n + 2
	var ter := PackedByteArray()
	ter.resize(cote * cote)
	var eau := PackedByteArray()     # 0 terre, 1 lac, 2 mer, 3 rivière (gué)
	eau.resize(cote * cote)
	var biomes: Array = []
	biomes.resize(cote * cote)
	for dj in cote:
		for di in cote:
			var s := sommet_brut(i0 + di, j0 + dj)
			var k := dj * cote + di
			ter[k] = s[0]
			biomes[k] = s[1]
			eau[k] = CODES_EAU[s[2]]
	# berges : un sommet de terre voisin de l'eau prend le terrain de rive de son biome (sable sur
	# la côte et dans les pays secs, boue ailleurs)
	var rive := PackedByteArray()
	rive.resize(cote * cote)
	for dj in range(1, cote - 1):
		for di in range(1, cote - 1):
			var k := dj * cote + di
			if eau[k] != 0:
				continue
			var mer := false
			var douce := false
			for d in [-1, 1, -cote, cote, -cote - 1, -cote + 1, cote - 1, cote + 1]:
				if eau[k + d] == 2:
					mer = true
				elif eau[k + d] != 0:
					douce = true
			if mer or douce:
				rive[k] = 2 if mer else 1
				var bd := biome_def(biomes[k])
				var id_rive: String = conf["cote"]["terrain"] if mer else bd.get("rive", "sable")
				if biomes[k] != "montagne":
					ter[k] = index_terrain[id_rive]
				if mer and biomes[k] != "montagne":
					biomes[k] = conf["cote"]["id"]
	return {"cx": cx, "cy": cy, "i0": i0, "j0": j0, "cote": cote, "terrains": ter, "eau": eau,
		"rive": rive, "biomes": biomes, "objets": _peupler(cx, cy, i0, j0, cote, ter, eau, rive, biomes)}


# ------------------------------------------------------------------ peuplement
var _regles_cache: Array = []


## Règles de data/peuplement/ applicables à la carte (objets exclus retirés).
func regles() -> Array:
	if not _regles_cache.is_empty():
		return _regles_cache
	var p: Dictionary = conf.get("peuplement", {})
	var exclus: Array = p.get("exclus", [])
	var exclus_actions: Array = p.get("exclus_actions", [])
	var exclus_plans: Array = p.get("exclus_plans", [])
	var exclus_cat: Array = p.get("exclus_categories", [])
	var predateurs: bool = Donnees.generation.get("predateurs", true)
	for r in Donnees.peuplement:
		if r.has("distance_camp_min_px") and not predateurs:
			continue
		var objets := []
		for o in r.get("objets", []):
			var def: Dictionary = Donnees.objets.get(o.get("id", ""), {})
			if def.is_empty() or o["id"] in exclus or def.get("action", "") in exclus_actions \
					or def.get("plan", "") in exclus_plans \
					or def.get("categorie", "") in exclus_cat:
				continue
			objets.append(o)
		if not objets.is_empty():
			var r2: Dictionary = r.duplicate()
			r2["objets"] = objets
			_regles_cache.append(r2)
	return _regles_cache


func _tirer(rng: RandomNumberGenerator, objets: Array) -> String:
	var total := 0.0
	for o in objets:
		total += float(o.get("poids", 1.0))
	var t := rng.randf() * total
	for o in objets:
		t -= float(o.get("poids", 1.0))
		if t <= 0.0:
			return o["id"]
	return objets[-1]["id"]


func _peupler(cx: int, cy: int, i0: int, j0: int, cote: int, ter: PackedByteArray, eau: PackedByteArray,
		rive: PackedByteArray, biomes: Array) -> Array:
	var p: Dictionary = conf.get("peuplement", {})
	var z := int(p.get("zone_cases", 6))
	var mult := float(p.get("multiplicateur", 1.0))
	var ecart := float(p.get("ecart_min", 10))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "carte", cx, cy])
	var res: Array = []
	var poses: Array = []      # positions déjà prises
	var grands: Array = []     # [position, rayon] des grands éléments (arbres, gros rochers)
	var eg: Dictionary = p.get("ecart_grands", {})
	var larg_min := float(eg.get("largeur_min", 1e9))
	var f_grand := float(eg.get("facteur", 0.5))
	var n := n_morceau
	for zj in range(0, n, z):
		for zi in range(0, n, z):
			# biome de la zone : celui de son sommet central
			var kc := (1 + zj + z / 2) * cote + (1 + zi + z / 2)
			var biome_zone: String = biomes[kc]
			for r in regles():
				if not (biome_zone in r.get("biomes", [])):
					continue
				var type: String = r.get("type", "sol")
				if type in ["crete", "falaise"] and biome_zone != "montagne" and biome_zone != "collines":
					continue
				if rng.randf() > float(r.get("chance", 1.0)) * mult:
					continue
				var g: Array = r.get("grappe", [1, 1])
				var nb := rng.randi_range(int(g[0]), int(g[1]))
				for _q in nb:
					# une case de la zone, au hasard, qui convient à la règle
					for _essai in 6:
						var di := zi + rng.randi_range(0, z - 1)
						var dj := zj + rng.randi_range(0, z - 1)
						var k := (1 + dj) * cote + (1 + di)
						if eau[k] != 0 or biomes[k] != biome_zone and biomes[k] != conf["cote"]["id"]:
							continue
						if (type == "berge") != (rive[k] != 0):
							continue
						var pos := Vector2((i0 + 1 + di) * case_u + rng.randf_range(2.0, case_u - 2.0),
							(j0 + 1 + dj) * case_u + rng.randf_range(2.0, case_u - 2.0))
						var libre := true
						for q in poses:
							if q.distance_to(pos) < ecart:
								libre = false
								break
						if not libre:
							continue
						var id := _tirer(rng, r["objets"])
						var larg := float(Donnees.objets[id].get("sprite", {}).get("cadre", [0, 0])[0])
						if larg >= larg_min:
							var r_g := larg * f_grand
							for q in grands:
								if q[0].distance_to(pos) < maxf(r_g, q[1]):
									libre = false
									break
							if not libre:
								continue
							grands.append([pos, r_g])
						poses.append(pos)
						res.append({"id": id, "pos": pos, "cle": "%d:%d:%d" % [cx, cy, res.size()]})
						break
	# éclats de lumière sur l'eau
	var pe := int(conf.get("reflets", {}).get("par_cases", 10))
	for dj in n:
		for di in n:
			var k := (1 + dj) * cote + (1 + di)
			if eau[k] != 0 and rng.randi() % pe == 0:
				res.append({"id": "_reflet", "pos": Vector2((i0 + 1 + di) * case_u + rng.randf_range(0, case_u),
					(j0 + 1 + dj) * case_u + rng.randf_range(0, case_u)), "cle": ""})
	return res
