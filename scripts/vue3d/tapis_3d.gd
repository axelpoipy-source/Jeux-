extends Node3D
## Le tapis d'un morceau de pays (Axel, 2 janvier 2027 : « le monde fait très vide ») : prairies de hautes herbes, nappes de
## fleurs, fougères basses, laîches, coussins de toundra. Ce n'est que du décor, comme l'herbe rase : rien à ramasser, rien
## qui arrête le pas. Il pousse par nappes tirées de la graine, laisse nus les chemins, les champs, la terre dégagée et
## la place de chaque chose posée, et se voit bien plus loin que l'herbe rase.
## Réglages : data/vue3d.json « tapis » ; modèles : outils/modeles3d/tapis.py ; matière : herbe.gdshader.

const PAN := 12                        # cases de côté d'un carré : ce qu'on dessine d'un trait
static var _bruits: Dictionary = {}    # « graine nom » -> FastNoiseLite
var terrain: Node3D


static func bruit(graine: int, nom: String, long_m: float) -> FastNoiseLite:
	var cle := "%d %s" % [graine, nom]
	if not _bruits.has(cle):
		if _bruits.size() > 40:
			_bruits.clear()
		var b := FastNoiseLite.new()
		b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		b.seed = hash([graine, "tapis", nom]) & 0x7fffffff
		b.frequency = 1.0 / long_m
		b.fractal_octaves = 2
		_bruits[cle] = b
	return _bruits[cle]


func batir(t: Node3D) -> void:
	terrain = t
	var vue: Node3D = t.vue
	var carte: Node2D = vue.carte
	var c: Dictionary = vue.conf["tapis"]
	var n: int = t.n
	var q: int = n * t.FIN + 1
	var coin = t.m * n
	var u: float = carte.case_u
	# la place de chaque chose : on voit toujours ce qu'on peut ramasser
	var prises := {}
	var libres: Array = c["par_dessus"]
	for o in t.donnees["objets"]:
		var def: Dictionary = carte.def_carte(o["id"]) if not str(o["id"]).begins_with("_") else {}
		if def.is_empty() or def.has("comportement") or str(def.get("categorie", "")) in libres or carte.retires.has(o["cle"]):
			continue
		prises[Vector2i((o["pos"] / u).floor())] = true
	var creuses := {}
	for sys in [carte.canaux, carte.fosses]:
		if sys != null:
			creuses.merge(sys.murs)
	# le milieu de chaque case, et les nappes qui peuvent y pousser
	var selon: Dictionary = carte.gen.conf.get("milieux", {}).get("selon_terrain", {})
	var cote: int = t.donnees["cote"]
	var milieux := {}
	for j in range(0, n, 4):
		for i in range(0, n, 4):
			var k: int = (j + 3) * cote + i + 3
			var b: String = t.donnees["biomes"][k]
			milieux[str(selon[b].get(carte.gen.terrains[t.donnees["terrains"][k]]["id"], b)) if selon.has(b) else b] = true
	var nappes: Array = c["nappes"].filter(func(x): return x["milieux"].any(func(y): return milieux.has(y)))
	if nappes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([carte.gen.graine, "tapis3d", t.m])
	var de_loin := {}                      # modèle -> les touffes de tout le morceau : au loin, un seul trait par plante
	for pj in n / PAN:
		for pi in n / PAN:
			var par := {}
			var pleins: Array = vue.formes.pleins((Vector2(coin) + Vector2(pi, pj) * PAN) * u, PAN * u)
			for x in nappes:
				if Souffle.trop():
					await Souffle.pause()
				var br := bruit(carte.gen.graine, str(x.get("bruit", x["modeles"][0])), float(x["long_m"]))
				var seuil := float(x["seuil"])
				var taille: Array = x.get("taille", [0.8, 1.15])
				var noms: Array = x["modeles"]
				var sol_min := float(x.get("herbe_min", 0.35))
				for e in int(PAN * PAN * float(x["par_m2"])):
					var g := Vector2(pi + rng.randf(), pj + rng.randf()) * PAN
					var tire := rng.randf()
					var nom: String = noms[rng.randi() % noms.size()]
					var tour := rng.randf() * TAU
					var ec := rng.randf_range(float(taille[0]), float(taille[1]))
					var cs = coin + Vector2i(g)
					var dedans := (br.get_noise_2d(coin.x + g.x, coin.y + g.y) - seuil) / 0.16
					if tire > dedans or prises.has(cs) or carte.nus.has(cs):
						continue
					var k := int(g.y * t.FIN) * q + int(g.x * t.FIN)
					if t._sol_u[k].x < sol_min or t.niveaux[k] > -1.2 or t._falaises[k] > 0.3 or t._foule(g) > -0.35:
						continue
					var kb := roundi(g.y + 1.0) * cote + roundi(g.x + 1.0)
					var b: String = t.donnees["biomes"][kb]
					if selon.has(b):
						b = str(selon[b].get(carte.gen.terrains[t.donnees["terrains"][kb]]["id"], b))
					if not b in x["milieux"]:
						continue
					var p: Vector2 = (Vector2(coin) + g) * u
					if creuses.has(Enceinte.case_de(p)) or vue.formes.perce(pleins, p, 0.3 * ec * vue.U) or not vue.formes.libre(p, 2.0):
						continue
					# au coeur de la nappe, plus haut et plus serré qu'à son bord
					var haut := ec * lerpf(0.72, 1.0, clampf(dedans * 0.6, 0.0, 1.0))
					if not par.has(nom):
						par[nom] = []
					var s := Basis(Vector3.UP, tour).scaled(Vector3(ec, haut, ec))
					var sol: Color = (t._sol_c[k] as Color).srgb_to_linear()
					var ton := 0.84 + 0.28 * float((rng.state >> 20) & 255) / 255.0      # deux fleurs voisines n'ont pas tout à fait la même teinte
					par[nom].append(PackedFloat32Array([s.x.x, s.y.x, s.z.x, g.x, s.x.y, s.y.y, s.z.y, t.hauteur(p) - 0.02, s.x.z, s.y.z, s.z.z, g.y,
						ton, ton, ton * 0.98, 1.0, sol.r, sol.g, sol.b, 1.0 - t._sol_u[k].y]))
			for nom in par:
				if not de_loin.has(nom):
					de_loin[nom] = []
				de_loin[nom].append_array(par[nom])
				await _trait(nom, par[nom], rng, false, Vector3(pi + 0.5, 0, pj + 0.5) * PAN, PAN)
	for nom in de_loin:
		if de_loin[nom].size() < 5:        # trois brins au loin ne valent pas un trait de plus
			continue
		await _trait(nom + "_loin", de_loin[nom], rng, true, Vector3(n * 0.5, 0, n * 0.5), n)


## Un trait : toutes les touffes d'une plante dans un carré. Mêlées : un appareil modeste n'en dessine que les premières,
## prises partout. Chaque touffe passe d'elle-même du modèle fin au modèle simple (herbe.gdshader « pres »).
func _trait(nom: String, touffes: Array, rng: RandomNumberGenerator, loin: bool, milieu: Vector3, cote_m: float) -> void:
	if Souffle.trop():
		await Souffle.pause()
	for i in range(touffes.size() - 1, 0, -1):
		var w := rng.randi() % (i + 1)
		var v: PackedFloat32Array = touffes[i]
		touffes[i] = touffes[w]
		touffes[w] = v
	var nombres := PackedFloat32Array()
	for v in touffes:
		nombres.append_array(v)
	if loin:
		for k in range(15, nombres.size(), 20):
			nombres[k] = 0.5                 # dit au shader : je suis le modèle simple
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                     # sans elles, ce rendu multiplie les couleurs du modèle par n'importe quoi
	mm.use_custom_data = true
	mm.mesh = terrain.vue.maillage(nom)
	mm.instance_count = touffes.size()
	mm.buffer = nombres
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# le moteur mesure la distance au milieu de la boîte : celle du carré, à sa vraie hauteur
	var bas := INF
	var haut := -INF
	for k in range(7, nombres.size(), 20):
		bas = minf(bas, nombres[k])
		haut = maxf(haut, nombres[k])
	mi.custom_aabb = AABB(Vector3(milieu.x - cote_m * 0.5 - 0.5, bas, milieu.z - cote_m * 0.5 - 0.5), Vector3(cote_m + 1.0, haut - bas + 1.5, cote_m + 1.0))
	mi.set_meta("loin", loin)
	add_child(mi)
	regler(mi)
	eclaircir(terrain.vue.camera.global_position)


## Selon la qualité de l'appareil : jusqu'où il se voit, et quelle part de ses touffes (data/vue3d.json « allege »).
func regler(mi: MultiMeshInstance3D) -> void:
	var vue: Node3D = terrain.vue
	var c: Dictionary = vue.conf["tapis"]
	# la distance se compte au milieu du carré : on garde la demi-diagonale en plus, le shader coupe touffe par touffe
	mi.visibility_range_end = portee(vue) + terrain.n * 0.71 if mi.get_meta("loin") else pres(vue) + PAN * 0.71 + 0.5
	mi.multimesh.visible_instance_count = ceili(mi.multimesh.instance_count * lerpf(float(c["part_min"]), 1.0, vue.brins))


## Au loin, une fleur sur trois suffit à remplir l'image : elles s'éclaircissent peu à peu, quelques-unes à la fois.
func eclaircir(oeil: Vector3) -> void:
	var c: Dictionary = terrain.vue.conf["tapis"]
	var d := Vector2(oeil.x - global_position.x - terrain.n * 0.5, oeil.z - global_position.z - terrain.n * 0.5).length()
	var part := lerpf(1.0, float(c["part_loin"]), smoothstep(float(c["dru_m"]), float(c["clair_m"]), d)) * lerpf(float(c["part_min"]), 1.0, terrain.vue.brins)
	for mi in get_children():
		if mi.get_meta("loin"):
			var combien := ceili(mi.multimesh.instance_count * part)
			if absi(combien - mi.multimesh.visible_instance_count) > 3:
				mi.multimesh.visible_instance_count = combien


static func portee(vue: Node3D) -> float:
	return float(vue.conf.get("tapis", {}).get("portee_m", 78)) * lerpf(0.35, 1.0, vue.portee_herbe)


## Jusqu'où une touffe garde son modèle fin.
static func pres(vue: Node3D) -> float:
	return float(vue.conf.get("tapis", {}).get("pres_m", 13)) * lerpf(1.0, vue.finesse, 0.8)


func tout_regler() -> void:
	for mi in get_children():
		regler(mi)
