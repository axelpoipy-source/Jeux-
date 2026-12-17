class_name GenerateurMonde
extends RefCounted
## Construit la description d'un monde à partir d'une graine. Fonction pure :
## même graine + mêmes données = même monde. Utilisée par le jeu et par tests/.
## Tout l'aléatoire passe par des RandomNumberGenerator et un FastNoiseLite dérivés de la graine.


static func generer(graine: int, d: Node) -> Dictionary:
	var gen: Dictionary = d.generation
	var dernier := {}
	for tentative in int(gen.get("tentatives_max", 32)):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([graine, "monde", tentative])
		var seq := _assembler(rng, d)
		if seq.is_empty():
			continue
		# le monde est bordé par la mer : une côte à chaque bout (data/monde/generation.json)
		var cotes: Array = gen.get("cotes", [])
		if cotes.size() == 2 and seq.size() > 4:
			seq[0] = cotes[0]
			seq[-1] = cotes[1]
		var monde := {
			"graine": graine,
			"tentative": tentative,
			"segments": seq,
			"jointures_brume": _jointures(seq, d),
			"loin": _assembler_loin(rng, d, seq.size()),
			"largeur_segment": 480,
		}
		monde["largeur_px"] = seq.size() * 480
		monde["camp_x"] = int(gen["segment_depart"]) * 480 + 240
		_hauteurs(graine, monde, d)
		_peupler(rng, monde, d)
		var rapport := valider(monde, d)
		monde["rapport"] = rapport
		if rapport["valide"]:
			return monde
		dernier = monde
	return dernier


# ------------------------------------------------------------------ assemblage
static func _assembler(rng: RandomNumberGenerator, d: Node) -> Array:
	var gen: Dictionary = d.generation
	var couche: String = gen["couche_principale"]
	var n := int(gen["nombre_segments"])
	var depart := int(gen["segment_depart"])
	var candidats := []
	for s in d.segments:
		if s["couche"] == couche and s["biome"] == gen["biome_depart"]:
			candidats.append(s["id"])
	if candidats.is_empty():
		return []
	var seq := []
	seq.resize(n)
	seq[depart] = candidats[rng.randi_range(0, candidats.size() - 1)]
	for i in range(depart + 1, n):
		var v: Array = d.segments_par_id[seq[i - 1]]["voisins_autorises"]
		seq[i] = v[rng.randi_range(0, v.size() - 1)]
	for i in range(depart - 1, -1, -1):
		var precedents := []
		for s in d.segments:
			if s["couche"] == couche and seq[i + 1] in s["voisins_autorises"]:
				precedents.append(s["id"])
		if precedents.is_empty():
			return []
		seq[i] = precedents[rng.randi_range(0, precedents.size() - 1)]
	return seq


static func _jointures(seq: Array, d: Node) -> Array:
	# Jointure nette si le bord droit du segment de gauche déclare celui de droite ; sinon brume.
	var res := []
	for i in range(1, seq.size()):
		var a: Dictionary = d.segments_par_id[seq[i - 1]]
		if not (seq[i] in a["bords"]["droit"]):
			res.append(i)
	return res


static func _assembler_loin(rng: RandomNumberGenerator, d: Node, n_principal: int) -> Array:
	var ids := []
	for s in d.segments:
		if s["couche"] == "loin":
			ids.append(s["id"])
	if ids.is_empty():
		return []
	var defil: float = d.fonds.get("couches", {}).get("loin", {}).get("defilement", 0.2)
	var n := int(ceil(n_principal * defil)) + 4
	var seq := [ids[rng.randi_range(0, ids.size() - 1)]]
	for i in range(1, n):
		var v: Array = d.segments_par_id[seq[i - 1]]["voisins_autorises"]
		seq.append(v[rng.randi_range(0, v.size() - 1)])
	return seq


# ------------------------------------------------------------------ relief
static func _hauteurs(graine: int, monde: Dictionary, d: Node) -> void:
	var b: Dictionary = d.biomes
	var pas := int(b["pas_colonne_px"])
	var par_seg := 480 / pas
	var seq: Array = monde["segments"]
	var n_col := seq.size() * par_seg + 1
	var amp := []
	for c in n_col:
		var s: Dictionary = d.segments_par_id[seq[min(c / par_seg, seq.size() - 1)]]
		amp.append(float(b["biomes"][s["biome"]]["amplitude_px"]))
	# lissage pour que les biomes se fondent les uns dans les autres
	var demi := int(b["lissage_colonnes"]) / 2
	var lisse := []
	for c in n_col:
		var somme := 0.0
		var nb := 0
		for k in range(c - demi, c + demi + 1):
			if k >= 0 and k < n_col:
				somme += amp[k]
				nb += 1
		lisse.append(somme / nb)
	var bas := FastNoiseLite.new()
	bas.seed = graine
	bas.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bas.frequency = float(b["bruit"]["frequence_basse"])
	var haut := FastNoiseLite.new()
	haut.seed = graine + 1
	haut.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	haut.frequency = float(b["bruit"]["frequence_haute"])
	var ph := float(b["bruit"]["poids_haute"])
	var base := float(b["hauteur_base_px"])
	var h := []
	for c in n_col:
		var x := float(c * pas)
		var v := (1.0 - ph) * bas.get_noise_1d(x) + ph * haut.get_noise_1d(x)
		h.append(base - lisse[c] * v * 1.3)
	# lits de rivière
	var eaux := []
	for i in seq.size():
		var s: Dictionary = d.segments_par_id[seq[i]]
		var lit = b["biomes"][s["biome"]].get("lit")
		if lit == null:
			continue
		var x0 := i * 480 + int(lit["centre_px"]) - int(lit["largeur_px"]) / 2
		var x1 := x0 + int(lit["largeur_px"])
		var c0 := x0 / pas
		var c1 := x1 / pas
		var bord: float = (h[c0] + h[c1]) / 2.0
		for c in range(c0, c1 + 1):
			var t := float(c - c0) / float(c1 - c0)
			var creux := sin(t * PI) * float(lit["profondeur_px"])
			h[c] = lerp(h[c], bord, sin(t * PI)) + creux
		var surface: float = bord + float(lit["profondeur_px"]) - float(lit["niveau_eau_px"])
		eaux.append({"x0": x0, "x1": x1, "surface": int(round(surface)), "gue_x": i * 480 + 240})
	# mer aux côtes : le sol plonge sous l'eau du côté du large
	for i in seq.size():
		var s: Dictionary = d.segments_par_id[seq[i]]
		var mer = b["biomes"][s["biome"]].get("mer")
		if mer == null or not s.has("large"):
			continue
		var larg := int(mer["largeur_px"])
		var gauche: bool = s["large"] == "gauche"
		var x0 := i * 480 if gauche else (i + 1) * 480 - larg
		var x1 := x0 + larg
		var c_plage := (x1 if gauche else x0) / pas
		var niveau: float = h[c_plage]
		for c in range(x0 / pas, x1 / pas + 1):
			if c < 0 or c >= n_col:
				continue
			# distance au rivage, de 0 (plage) à 1 (large)
			var t := float(abs(c * pas - (x1 if gauche else x0))) / float(larg)
			h[c] = niveau + clampf(t * 3.0, 0.0, 1.0) * float(mer["profondeur_px"])
		eaux.append({"x0": x0, "x1": x1, "surface": int(round(niveau + float(mer["niveau_eau_px"]))), "gue_x": -1, "mer": true})
	var entiers := []
	for v in h:
		entiers.append(int(round(v)))
	monde["pas_colonne"] = pas
	monde["hauteurs"] = entiers
	monde["eaux"] = eaux


static func hauteur_a(monde: Dictionary, x: float) -> float:
	var pas: int = monde["pas_colonne"]
	var hs: Array = monde["hauteurs"]
	x = clamp(x, 0.0, float((hs.size() - 1) * pas))
	var c := int(x / pas)
	if c >= hs.size() - 1:
		return hs[-1]
	var t := (x - c * pas) / pas
	return lerp(float(hs[c]), float(hs[c + 1]), t)


# ------------------------------------------------------------------ peuplement
static func _tirer(rng: RandomNumberGenerator, liste: Array) -> String:
	var total := 0.0
	for o in liste:
		total += float(o["poids"])
	var r := rng.randf() * total
	for o in liste:
		r -= float(o["poids"])
		if r <= 0.0:
			return o["id"]
	return liste[-1]["id"]


static func _peupler(rng: RandomNumberGenerator, monde: Dictionary, d: Node) -> void:
	var gen: Dictionary = d.generation
	var camp_x: int = monde["camp_x"]
	var libre := int(gen["camp_libre_px"])
	var objets := []
	var seq: Array = monde["segments"]
	for i in seq.size():
		var s: Dictionary = d.segments_par_id[seq[i]]
		for a in s["points_ancrage"]:
			for tag in a["tags"]:
				for r in d.peuplement:
					if not (s["biome"] in r["biomes"]) or r["type"] != a["type"] or r["tag"] != tag:
						continue
					if r.has("chance") and rng.randf() > float(r["chance"]):
						continue
					var nb := rng.randi_range(int(r["grappe"][0]), int(r["grappe"][1]))
					for k in nb:
						var e := int(r["etalement_px"])
						var x := i * 480 + int(a["x"]) + (rng.randi_range(-e, e) if e > 0 else 0)
						if abs(x - camp_x) < max(libre, int(r.get("distance_camp_min_px", 0))):
							continue
						# altitude au-dessus du niveau de base (px) : la faune de montagne vit en hauteur
						var alt: float = float(d.biomes["hauteur_base_px"]) - hauteur_a(monde, x)
						if alt < float(r.get("altitude_min_px", -INF)) or alt > float(r.get("altitude_max_px", INF)):
							continue
						objets.append({"id": _tirer(rng, r["objets"]), "x": x, "segment": i})
	# poissons dans chaque étendue d'eau, espèces selon le milieu
	var conf_poissons: Dictionary = gen.get("poissons", {})
	for e in monde.get("eaux", []):
		var milieu: String = "mer" if e.get("mer", false) else d.segments_par_id[seq[clampi(int((e["x0"] + e["x1"]) / 2) / 480, 0, seq.size() - 1)]]["biome"]
		var cp: Dictionary = conf_poissons.get(milieu, {})
		if cp.is_empty():
			continue
		var nb := rng.randi_range(int(cp["nombre"][0]), int(cp["nombre"][1]))
		for k in nb:
			var x := rng.randi_range(int(e["x0"]) + 12, int(e["x1"]) - 12)
			objets.append({"id": _tirer(rng, cp["especes"]), "x": x, "segment": clampi(x / 480, 0, seq.size() - 1)})
	# garanties autour du camp de départ
	var depart := int(gen["segment_depart"])
	for g0 in gen.get("garanties", []):
		var g: Dictionary = g0.duplicate()
		var variantes := []  # garantie par catégorie de la bibliothèque : variante tirée par biome
		if g.has("categorie"):
			for id in d.objets:
				if d.objets[id].get("categorie", "") == g["categorie"]:
					variantes.append(id)
			variantes.sort()
			g["objet"] = g["categorie"]
		var rayon := int(g["rayon_segments"])
		var dmin := int(g.get("distance_min_segments", 0))
		var biomes_ok: Array = g.get("biomes", []).duplicate()
		for r in d.peuplement:
			for o in r["objets"]:
				if (o["id"] == g["objet"] or o["id"] in variantes) and r["tag"] == "interactif":
					biomes_ok.append_array(r["biomes"])
		var essais := 0
		while _compter(objets, g["objet"], depart, rayon, variantes) < int(g["minimum"]) and essais < 200:
			essais += 1
			var i := rng.randi_range(max(0, depart - rayon), min(seq.size() - 1, depart + rayon))
			if abs(i - depart) < dmin:
				continue
			if not (d.segments_par_id[seq[i]]["biome"] in biomes_ok):
				continue
			var x := i * 480 + rng.randi_range(24, 456)
			if abs(x - camp_x) < libre:
				continue
			var id_pose: String = g["objet"]
			if not variantes.is_empty():
				var biome: String = d.segments_par_id[seq[i]]["biome"]
				var ok := []
				for v in variantes:
					if biome in d.objets[v].get("biomes", []):
						ok.append(v)
				if ok.is_empty():
					continue
				id_pose = ok[rng.randi_range(0, ok.size() - 1)]
			objets.append({"id": id_pose, "x": x, "segment": i})
	objets.sort_custom(func(a, b): return a["x"] < b["x"] or (a["x"] == b["x"] and a["id"] < b["id"]))
	for k in objets.size():
		objets[k]["index"] = k
	monde["objets"] = objets
	# premier plan de cadrage : silhouettes devant le jeu, sans logique
	var cadre := []
	for i in seq.size():
		var biome: String = d.segments_par_id[seq[i]]["biome"]
		for r in d.cadrage:
			if biome in r["biomes"]:
				for k in rng.randi_range(int(r["nombre"][0]), int(r["nombre"][1])):
					cadre.append({"id": _tirer(rng, r["objets"]), "x": i * 480 + rng.randi_range(0, 479)})
	monde["cadrage"] = cadre


static func _compter(objets: Array, id: String, depart: int, rayon: int, variantes: Array = []) -> int:
	var n := 0
	for o in objets:
		if (o["id"] == id or o["id"] in variantes) and abs(int(o["segment"]) - depart) <= rayon:
			n += 1
	return n


# ------------------------------------------------------------------ validation
static func valider(monde: Dictionary, d: Node) -> Dictionary:
	var gen: Dictionary = d.generation
	var erreurs := []
	var seq: Array = monde["segments"]
	var depart := int(gen["segment_depart"])
	if d.segments_par_id[seq[depart]]["biome"] != gen["biome_depart"]:
		erreurs.append("segment de départ hors biome %s" % gen["biome_depart"])
	# lieux clés et distances
	for lieu in gen.get("lieux_cles", []):
		var meilleure := 9999
		if lieu.has("objet"):
			for o in monde["objets"]:
				if o["id"] == lieu["objet"]:
					meilleure = min(meilleure, abs(int(o["segment"]) - depart))
		elif lieu.has("ancrage"):
			for i in seq.size():
				for a in d.segments_par_id[seq[i]]["points_ancrage"]:
					if a["type"] == lieu["ancrage"]:
						meilleure = min(meilleure, abs(i - depart))
		if meilleure < int(lieu["distance_min_segments"]) or meilleure > int(lieu["distance_max_segments"]):
			erreurs.append("lieu clé %s à %s segments du départ" % [lieu["id"], str(meilleure) if meilleure < 9999 else "∞"])
	# accessibilité : pente franchissable partout entre le camp et le gué le plus proche
	var pente_max := int(gen["pente_max_px"])
	var hs: Array = monde["hauteurs"]
	var pas: int = monde["pas_colonne"]
	var gue_x := -1
	for e in monde.get("eaux", []):
		if e.get("mer", false):
			continue
		if gue_x < 0 or abs(e["gue_x"] - monde["camp_x"]) < abs(gue_x - monde["camp_x"]):
			gue_x = e["gue_x"]
	if gue_x < 0:
		erreurs.append("aucun gué")
	else:
		var c0 := int(min(gue_x, monde["camp_x"])) / pas
		var c1 := int(max(gue_x, monde["camp_x"])) / pas
		for c in range(c0, c1):
			if abs(hs[c + 1] - hs[c]) > pente_max:
				erreurs.append("gué inaccessible : pente de %d px en x=%d" % [abs(hs[c + 1] - hs[c]), c * pas])
				break
	# pente partout (le monde entier doit rester praticable)
	for c in hs.size() - 1:
		if abs(hs[c + 1] - hs[c]) > pente_max:
			erreurs.append("pente infranchissable en x=%d" % (c * pas))
			break
	for g in gen.get("garanties", []):
		var quoi: String = g.get("objet", g.get("categorie", ""))
		var variantes := []
		if g.has("categorie"):
			for id in d.objets:
				if d.objets[id].get("categorie", "") == quoi:
					variantes.append(id)
		var n := _compter(monde["objets"], quoi, depart, int(g["rayon_segments"]), variantes)
		if n < int(g["minimum"]):
			erreurs.append("seulement %d %s près du départ (minimum %d)" % [n, quoi, g["minimum"]])
	return {"valide": erreurs.is_empty(), "erreurs": erreurs}


static func empreinte(monde: Dictionary) -> String:
	var copie = monde.duplicate(true)
	copie.erase("rapport")
	return JSON.stringify(copie).md5_text()
