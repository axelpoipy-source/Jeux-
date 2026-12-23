class_name GenerateurGrotte
extends RefCounted
## L'intérieur d'une grotte : des salles reliées par des galeries sinueuses, creusées dans la roche.
## Tout découle de la graine du monde et de la clé de l'entrée (data/carte/grottes.json). Le réseau
## occupe quelques morceaux de la même grille que le monde, très loin au sud : le reste du jeu
## (collisions, objets, sauvegarde, carte dévoilée) le parcourt comme n'importe quel terrain.

const SOL := 0
const ROCHE := 1
const EAU := 2

var conf: Dictionary
var cle := ""
var case_u := 16.0
var n := 24                          # cases par morceau
var l := 96                          # taille du réseau, en cases
var h := 72
var origine := Vector2i.ZERO         # sommet du monde au coin haut gauche du réseau
var cases := PackedByteArray()       # l x h sommets : SOL, ROCHE ou EAU
var salles: Array = []               # [{"c": Vector2, "r": Vector2, "role", "profondeur"}] ; 0 : l'entrée
var culs: Array = []                 # bouts des culs-de-sac (Vector2, en cases)
var sortie := Vector2.ZERO           # point de sortie (unités du monde)
var arrivee := Vector2.ZERO          # où l'on arrive en entrant
var objets: Array = []               # [{"id", "pos", "cle", "biome"}] ; une bête chez elle : "taniere", "dedans"
var habitee = null                   # espèce qui vit ici, "" : personne, null : grotte ouverte avant le 23/12
var _passage: Array = []             # axe des galeries (Vector2, en cases) : jamais bouché
var _rng := RandomNumberGenerator.new()
var _bruit := FastNoiseLite.new()
var _etapes: Array[Callable] = []    # ce qui reste à creuser, dans l'ordre (avancer)


## peu_a_peu : rien n'est encore creusé, chaque appel d'avancer() fait une étape.
func _init(graine: int, c: String, morceau: Vector2i, biome_dehors: String, cu: float, nm: int, peu_a_peu := false, bete = null) -> void:
	conf = Donnees.grottes
	cle = c
	habitee = bete
	case_u = cu
	n = nm
	var t: Array = conf.get("taille_morceaux", [4, 3])
	l = int(t[0]) * n
	h = int(t[1]) * n
	origine = morceau * n
	_rng.seed = hash([graine, "interieur", c])
	_bruit.seed = hash([graine, "parois", c]) & 0x7fffffff
	_bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bruit.frequency = 0.16
	cases.resize(l * h)
	cases.fill(ROCHE)
	_etapes = [_placer_salles, _relier, _nettoyer, _nettoyer, _fermer_le_seuil,
		_attribuer_roles.bind(biome_dehors), _peupler.bind(biome_dehors)]
	if not peu_a_peu:
		while avancer():
			pass


## Creuse l'étape suivante ; vrai tant qu'il en reste.
func avancer() -> bool:
	if not _etapes.is_empty():
		_etapes.pop_front().call()
	return not _etapes.is_empty()


func _fermer_le_seuil() -> void:
	# derrière le seuil, la roche se referme, sauf la brèche par où entre le jour
	var br: Dictionary = conf.get("entree", {}).get("breche", {})
	var bas := floori(sortie.y / case_u) - origine.y + 1
	var milieu := sortie.x / case_u - origine.x
	for y in range(bas, h):
		for x in l:
			var breche := y < bas + int(br.get("profondeur_cases", 0)) and y < h - 1 \
				and absf(x - milieu) < float(br.get("demi_largeur_cases", 0))
			cases[y * l + x] = SOL if breche else ROCHE


func _entre(cle_conf: String, defaut: Array) -> float:
	var p: Array = conf.get(cle_conf, defaut)
	return _rng.randf_range(float(p[0]), float(p[1]))


func _nombre(p: Array) -> int:
	return _rng.randi_range(int(p[0]), int(p[1]))


## État du sommet local (x, y) ; hors du réseau, c'est la roche.
func a(x: int, y: int) -> int:
	return cases[y * l + x] if x >= 0 and y >= 0 and x < l and y < h else ROCHE


# ------------------------------------------------------------------ creusement
func _creuser(c: Vector2, r: Vector2) -> void:
	var irr := float(conf.get("irregularite", 1.0))
	for y in range(floori(c.y - r.y - 2), ceili(c.y + r.y + 2) + 1):
		for x in range(floori(c.x - r.x - 2), ceili(c.x + r.x + 2) + 1):
			# une marge de roche tout autour du réseau
			if x < 3 or y < 3 or x > l - 4 or y > h - 4:
				continue
			var d := Vector2((x - c.x) / r.x, (y - c.y) / r.y).length()
			if (d - 1.0) * minf(r.x, r.y) < _bruit.get_noise_2d(x, y) * irr:
				cases[y * l + x] = SOL


func _placer_salles() -> void:
	var m := float(conf.get("marge_cases", 7))
	var e: Dictionary = conf.get("entree", {})
	var re: Array = e.get("rayon", [4.5, 3.8])
	var couloir := float(e.get("couloir_cases", 5))
	var bas := Vector2(roundf(l * _rng.randf_range(0.35, 0.65)), h - 6.0)
	var c0 := bas - Vector2(0, couloir + float(re[1]))
	salles.append({"c": c0, "r": Vector2(float(re[0]), float(re[1])), "role": "entree", "profondeur": 0.0})
	# le couloir d'entrée descend tout droit vers la lumière
	var lc := float(e.get("largeur_couloir", 2.4))
	var y := c0.y
	while y <= bas.y:
		_creuser(Vector2(bas.x, y), Vector2(lc, lc))
		_passage.append(Vector2(bas.x, y))
		y += 0.5
	# la lumière du dehors, tout au bout du couloir
	sortie = (Vector2(origine) + bas + Vector2(0, lc - 1.0)) * case_u
	arrivee = sortie - Vector2(0, float(e.get("arrivee_px", 44)))
	var voulu := _nombre(conf.get("nombre", [6, 9]))
	var ecart := float(conf.get("ecart_salles_cases", 14))
	for _essai in 600:
		if salles.size() > voulu:
			break
		var r := Vector2(_entre("rayon_x", [4, 7]), _entre("rayon_y", [3.4, 5]))
		var c := Vector2(_rng.randf_range(m + r.x, l - m - r.x), _rng.randf_range(m + r.y, h - m - r.y - 6.0))
		var libre := true
		for s in salles:
			if Vector2(c.x - s["c"].x, (c.y - s["c"].y) * 1.15).length() < ecart:
				libre = false
				break
		if libre:
			salles.append({"c": c, "r": r, "role": "", "profondeur": 0.0})
	for s in salles:
		_creuser(s["c"], s["r"])


## Galeries : l'arbre le plus court à partir de l'entrée, quelques boucles, des culs-de-sac.
func _relier() -> void:
	var liens := {}
	var reliees := [0]
	while reliees.size() < salles.size():
		var mieux := [INF, 0, 0]
		for i in reliees:
			for j in salles.size():
				if j in reliees:
					continue
				var d: float = salles[i]["c"].distance_to(salles[j]["c"])
				if d < mieux[0]:
					mieux = [d, i, j]
		var i0: int = mieux[1]
		var j0: int = mieux[2]
		salles[j0]["profondeur"] = float(salles[i0]["profondeur"]) + float(mieux[0])
		reliees.append(j0)
		liens[Vector2i(mini(i0, j0), maxi(i0, j0))] = true
		_galerie(salles[i0]["c"], salles[j0]["c"])
	var paires := []
	for i in range(1, salles.size()):
		for j in range(i + 1, salles.size()):
			if not liens.has(Vector2i(i, j)):
				paires.append([salles[i]["c"].distance_to(salles[j]["c"]), i, j])
	paires.sort_custom(func(p, q): return p[0] < q[0])
	for k in mini(_nombre(conf.get("boucles", [1, 2])), paires.size()):
		_galerie(salles[paires[k][1]]["c"], salles[paires[k][2]]["c"])
	var m := float(conf.get("marge_cases", 7))
	var voulus := _nombre(conf.get("culs_de_sac", [2, 4]))
	for _essai in 80:
		if culs.size() >= voulus:
			break
		var s: Dictionary = salles[_rng.randi_range(1, salles.size() - 1)]
		var bout: Vector2 = s["c"] + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10.0, 15.0)
		if bout.x < m or bout.y < m or bout.x > l - m or bout.y > h - m - 6.0:
			continue
		var isole := true
		for q in _passage:
			if q.distance_to(bout) < 6.5:
				isole = false
				break
		for q in salles:
			if Vector2((bout.x - q["c"].x) / (q["r"].x + 4.0), (bout.y - q["c"].y) / (q["r"].y + 4.0)).length() < 1.0:
				isole = false
		if isole:
			_galerie(s["c"], bout)
			_creuser(bout, Vector2(2.6, 2.6))
			culs.append(bout)


## Une galerie sinueuse de p à q : points intermédiaires écartés de la ligne droite.
func _galerie(p: Vector2, q: Vector2) -> void:
	var pts := [p, q]
	var s := float(conf.get("sinuosite", 0.25))
	var m := float(conf.get("marge_cases", 7)) - 1.0
	for _tour in 3:
		var suite := [pts[0]]
		for k in pts.size() - 1:
			var u: Vector2 = pts[k]
			var v: Vector2 = pts[k + 1]
			var mi := (u + v) * 0.5 + (v - u).orthogonal() * _rng.randf_range(-s, s)
			suite.append(Vector2(clampf(mi.x, m, l - m), clampf(mi.y, m, h - m)))
			suite.append(v)
		pts = suite
	var r := _entre("galerie", [1.9, 2.7])
	for k in pts.size() - 1:
		var u: Vector2 = pts[k]
		var v: Vector2 = pts[k + 1]
		var pas := maxi(1, ceili(u.distance_to(v) * 2.0))
		for i in pas:
			var c := u.lerp(v, float(i) / pas)
			_passage.append(c)
			# plus haute que large : la paroi du nord mange une case et demie de sol
			_creuser(c, Vector2(r, r + 0.7))
	_passage.append(q)


## Ôte les pointes de roche isolées et rebouche les trous d'une case (un passage ; il en faut deux).
func _nettoyer() -> void:
	var avant := cases.duplicate()
	for y in range(1, h - 1):
		for x in range(1, l - 1):
			var k := y * l + x
			var vois := int(avant[k - 1] == ROCHE) + int(avant[k + 1] == ROCHE) + int(avant[k - l] == ROCHE) + int(avant[k + l] == ROCHE)
			if avant[k] == ROCHE and vois <= 1:
				cases[k] = SOL
			elif avant[k] == SOL and vois >= 4:
				cases[k] = ROCHE


# ------------------------------------------------------------------ salles et trouvailles
func _attribuer_roles(biome_dehors: String) -> void:
	var libres := range(1, salles.size())
	libres.sort_custom(func(i, j): return salles[i]["profondeur"] > salles[j]["profondeur"])
	for r in conf.get("roles", []):
		var tire := _rng.randf()          # toujours tiré : un rôle retiré ne décale pas les suivants
		var la: bool = tire < float(r.get("chance", 1.0))
		if habitee != null and r.has("habitee"):
			la = str(r["habitee"]) == habitee
		if libres.is_empty() or not la:
			continue
		if r.has("biomes") and not (biome_dehors in r["biomes"]):
			continue
		var k := _rng.randi_range(0, mini(1, libres.size() - 1)) if r.get("loin", false) else _rng.randi_range(0, libres.size() - 1)
		var s: Dictionary = salles[libres[k]]
		libres.remove_at(k)
		s["role"] = r["id"]
		s["objets"] = r.get("objets", [])
		if r.get("lac", false):
			_creuser_lac(s)


## Un lac souterrain d'un côté de la salle, sans couper le passage.
func _creuser_lac(s: Dictionary) -> void:
	var cote := -1.0 if _rng.randf() < 0.5 else 1.0
	var r: Vector2 = s["r"] + Vector2(1.5, 1.0)
	_creuser(s["c"], r)
	var c: Vector2 = s["c"] + Vector2(cote * r.x * 0.35, r.y * 0.1)
	for y in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
		for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
			if a(x, y) != SOL or Vector2((x - c.x) / (r.x * 0.62), (y - c.y) / (r.y * 0.72)).length() > 1.0 + 0.2 * _bruit.get_noise_2d(x * 2, y * 2):
				continue
			if a(x, y - 1) == ROCHE or a(x, y - 2) == ROCHE or a(x, y + 1) == ROCHE or _pres_du_passage(Vector2(x, y), 2.0):
				continue
			cases[y * l + x] = EAU


func _pres_du_passage(p: Vector2, d: float) -> bool:
	for q in _passage:
		if absf(q.x - p.x) < d and absf(q.y - p.y) < d and q.distance_to(p) < d:
			return true
	return false


func _peupler(biome_dehors: String) -> void:
	var e: Dictionary = conf.get("entree", {})
	_ajouter(str(e.get("objet_sortie", "sortie_grotte")), sortie + Vector2(0, float(e.get("sortie_dy_px", 6))))
	for k in salles.size():
		var s: Dictionary = salles[k]
		for o in (e.get("objets", []) if k == 0 else s.get("objets", [])):
			_poser(o, s["c"], s["r"], biome_dehors)
	for k in range(1, salles.size()):
		for o in conf.get("par_salle", []):
			_poser(o, salles[k]["c"], salles[k]["r"], biome_dehors)
	for c in culs:
		for o in conf.get("cul_de_sac", []):
			_poser(o, c, Vector2(3, 3), biome_dehors)


func _ajouter(id: String, p: Vector2) -> void:
	objets.append({"id": id, "pos": p.round(), "cle": "s:%s:%d" % [cle, objets.size()], "biome": str(conf.get("biome", "grotte"))})


func _poser(o: Dictionary, c: Vector2, r: Vector2, biome_dehors: String) -> void:
	var id: String = o["id"]
	var nb := _nombre(o.get("nombre", [1, 1]))
	if not Donnees.objets.has(id) or (o.has("biomes") and not (biome_dehors in o["biomes"])):
		return
	var ou: String = o.get("ou", "sol")
	for _i in nb:
		var p := Vector2(INF, INF)
		match ou:
			"centre":
				p = _monde(c)
			"paroi":
				p = _au_pied_de_la_paroi(c, r, float(Donnees.objets[id].get("sprite", {}).get("cadre", [16, 16])[0]))
			_:
				p = _par_terre(c, r, _solide(id))
		if p.x != INF:
			_ajouter(id, p)
			if Donnees.objets[id].get("comportement", {}).has("taniere"):
				objets[-1]["taniere"] = objets[-1]["pos"]
				objets[-1]["dedans"] = true


func _monde(p: Vector2) -> Vector2:
	return (Vector2(origine) + p) * case_u


func _solide(id: String) -> bool:
	var d: Dictionary = Donnees.objets[id]
	var sol: Dictionary = Donnees.carte.get("peuplement", {}).get("solides", {})
	return sol.has(d.get("categorie", "")) or sol.has(id)


func _degage(p: Vector2, ecart: float) -> bool:
	for o in objets:
		if o["pos"].distance_to(p) < ecart:
			return false
	return true


## Un point du sol de la salle, hors de l'eau et de la paroi ; un objet qui barre la route se tient à
## l'écart du passage.
func _par_terre(c: Vector2, r: Vector2, solide: bool) -> Vector2:
	var ecart := float(conf.get("ecart_objets_px", 20))
	var libre := float(conf.get("passage_libre_px", 13)) / case_u + 1.0
	for _essai in 30:
		var q := c + Vector2(_rng.randf_range(-1, 1) * r.x, _rng.randf_range(-1, 1) * r.y)
		var x := roundi(q.x)
		var y := roundi(q.y)
		if a(x, y) != SOL or a(x, y - 1) != SOL or a(x, y - 2) != SOL or a(x - 1, y) != SOL or a(x + 1, y) != SOL or a(x, y + 1) != SOL:
			continue
		if solide and (_pres_du_passage(q, libre) or _cache_la_bete(_monde(q))):
			continue
		if _degage(_monde(q), ecart * (1.4 if solide else 1.0)):
			return _monde(q)
	return Vector2(INF, INF)


## Une colonne posée en p cacherait-elle la bête couchée dans sa salle ? (« devant_bete_px » : de côté, au
## nord et au sud d'elle.) Les grottes visitées avant le 23/12 gardent leurs pierres.
func _cache_la_bete(p: Vector2) -> bool:
	var z: Array = conf.get("devant_bete_px", [0, 0, 0])
	return habitee != null and objets.any(func(o): return o.has("dedans") and absf(p.x - o["pos"].x) < float(z[0]) \
		and p.y > o["pos"].y - float(z[1]) and p.y < o["pos"].y + float(z[2]))


## Le pied d'un pan de paroi droit, assez large pour y accrocher l'objet, qui regarde le joueur.
func _au_pied_de_la_paroi(c: Vector2, r: Vector2, largeur: float) -> Vector2:
	var demi := ceili(largeur / case_u * 0.5 - 0.4)
	var lieux: Array = []
	for y in range(floori(c.y - r.y - 4), ceili(c.y + 1.0)):
		for x in range(floori(c.x - r.x - 2), ceili(c.x + r.x + 2) + 1):
			var droit := true
			for k in range(-demi, demi + 1):
				if a(x + k, y) != ROCHE or a(x + k, y + 1) != SOL or a(x + k, y + 2) != SOL or a(x + k, y + 3) == ROCHE:
					droit = false
					break
			if droit:
				var p := _monde(Vector2(x, y + 0.5)) + Vector2(0, float(conf.get("paroi_hauteur_px", 26)) - 1.0)
				if _degage(p, maxf(float(conf.get("ecart_parois_px", 52)) if largeur > 24 else 24.0, largeur * 0.6 + 8.0)):
					lieux.append(p)
	return lieux[_rng.randi_range(0, lieux.size() - 1)] if not lieux.is_empty() else Vector2(INF, INF)
