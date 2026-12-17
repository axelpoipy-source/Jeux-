class_name GenerateurMonde
extends RefCounted
## Construit le monde à partir d'une graine. Fonctions pures : même graine + mêmes données =
## même monde. Utilisées par le jeu et par tests/.
##
## Le monde est sans fin : une suite de continents séparés par des océans, dans les deux sens.
## Chaque continent (avec l'océan qui le suit vers l'est) forme un « tronçon » généré à la
## demande, quand on s'en approche. Sa longueur, celle de son océan et tout son contenu ne
## dépendent que de la graine et de son rang k (0 = continent de départ, négatif vers l'ouest).
## Tout l'aléatoire passe par des RandomNumberGenerator et un FastNoiseLite dérivés de la graine.


# ------------------------------------------------------------------ monde
## Monde de départ : le continent 0 (validé) ; les autres se greffent avec etendre().
static func generer(graine: int, d: Node) -> Dictionary:
	var t := troncon(graine, 0, d)
	var monde := {
		"graine": graine,
		"largeur_segment": _seg(d),
		"pas_colonne": int(d.biomes["pas_colonne_px"]),
		"seg0": int(t["seg_debut"]),
		"segments": t["segments"].duplicate(),
		"col0": int(t["col0"]),
		"hauteurs": t["hauteurs"].duplicate(),
		"eaux": t["eaux"].duplicate(true),
		"objets": t["objets"].duplicate(true),
		"cadrage": t["cadrage"].duplicate(true),
		"camp_x": t["camp_x"],
		"tentative": t["tentative"],
		"rapport": t["rapport"],
		"k_min": 0,
		"k_max": 0,
		"troncons": [_resume(t)],
	}
	return monde


## Greffe au monde le tronçon voisin, à l'est (sens > 0) ou à l'ouest (sens < 0), et le renvoie.
static func etendre(monde: Dictionary, d: Node, sens: int) -> Dictionary:
	var k: int = int(monde["k_max"]) + 1 if sens > 0 else int(monde["k_min"]) - 1
	var t := troncon(int(monde["graine"]), k, d)
	var hs: Array = t["hauteurs"]
	if sens > 0:
		# la dernière colonne du monde et la première du tronçon tombent au même x
		monde["hauteurs"].resize(monde["hauteurs"].size() - 1)
		monde["hauteurs"].append_array(hs)
		monde["segments"].append_array(t["segments"])
		monde["k_max"] = k
		monde["troncons"].append(_resume(t))
	else:
		var avant: Array = hs.duplicate()
		avant.resize(avant.size() - 1)
		avant.append_array(monde["hauteurs"])
		monde["hauteurs"] = avant
		var segs: Array = t["segments"].duplicate()
		segs.append_array(monde["segments"])
		monde["segments"] = segs
		monde["seg0"] = int(t["seg_debut"])
		monde["col0"] = int(t["col0"])
		monde["k_min"] = k
		monde["troncons"].push_front(_resume(t))
	monde["eaux"].append_array(t["eaux"])
	monde["objets"].append_array(t["objets"])
	monde["cadrage"].append_array(t["cadrage"])
	return t


static func _resume(t: Dictionary) -> Dictionary:
	return {"k": t["k"], "seg_debut": t["seg_debut"], "seg_fin": t["seg_debut"] + t["segments"].size(),
		"continent_fin": t["seg_debut"] + int(t["longueur_continent"])}


## Bornes en x (px) des tronçons chargés.
static func x_min(monde: Dictionary) -> float:
	return float(int(monde["seg0"]) * int(monde["largeur_segment"]))


static func x_max(monde: Dictionary) -> float:
	return float((int(monde["seg0"]) + monde["segments"].size()) * int(monde["largeur_segment"]))


## Id du segment d'indice absolu i (bornes : le plus proche chargé).
static func segment_a(monde: Dictionary, i: int) -> String:
	var seq: Array = monde["segments"]
	return seq[clampi(i - int(monde["seg0"]), 0, seq.size() - 1)]


## Biome « pur » en x (seq = suite d'identifiants de segments, seg0 = indice du premier) : un
## segment de transition prend le biome de son voisin, changé au milieu.
static func biome_pur(seq: Array, seg0: int, x: float, d: Node) -> String:
	var seg := float(_seg(d))
	var i := int(floor(x / seg))
	var b: String = _biome_seq(seq, seg0, i, d)
	if b != "transition":
		return b
	return _biome_seq(seq, seg0, i - 1, d) if fposmod(x, seg) < seg / 2.0 else _biome_seq(seq, seg0, i + 1, d)


static func _biome_seq(seq: Array, seg0: int, i: int, d: Node) -> String:
	return d.segments_par_id[seq[clampi(i - seg0, 0, seq.size() - 1)]]["biome"]


## Frontières entre biomes purs d'une suite de segments : [[x, biome à gauche, biome à droite]…],
## dans l'ordre. Une frontière tombe au bord d'un segment ou au milieu d'un segment de transition.
static func frontieres(seq: Array, seg0: int, d: Node) -> Array:
	var seg := float(_seg(d))
	var res := []
	var prec := ""
	for j in seq.size():
		var i := seg0 + j
		for moitie in 2:
			var x := (float(i) + 0.25 + 0.5 * moitie) * seg
			var b := biome_pur(seq, seg0, x, d)
			if prec != "" and b != prec:
				var xf := float(i) * seg if moitie == 0 else (float(i) + 0.5) * seg
				res.append([xf, prec, b])
			prec = b
	return res


## Mélange progressif entre biomes (data/biomes « melange ») : près d'une frontière, le biome
## voisin gagne du terrain petit à petit. Renvoie [biome voisin, poids 0..poids_max] ou ["", 0].
static func melange(fr: Array, x: float, d: Node) -> Array:
	var conf: Dictionary = d.biomes.get("melange", {})
	if conf.is_empty() or fr.is_empty():
		return ["", 0.0]
	var exclus: Array = conf.get("sans_melange", [])
	var portee := float(conf["distance_px"])
	# frontière la plus proche (liste courte : quelques dizaines par continent)
	var meilleure: Array = []
	var dist := INF
	for f in fr:
		var dd: float = absf(float(f[0]) - x)
		if dd < dist:
			dist = dd
			meilleure = f
	if dist > portee:
		return ["", 0.0]
	var ici: String = meilleure[1] if x < float(meilleure[0]) else meilleure[2]
	var autre: String = meilleure[2] if x < float(meilleure[0]) else meilleure[1]
	if ici in exclus or autre in exclus:
		return ["", 0.0]
	return [autre, float(conf["poids_max"]) * (1.0 - dist / portee)]


## Biome du sol en x avec le mélange : des taches du biome voisin, de plus en plus fréquentes en
## approchant de la frontière (bruit lent dérivé de la graine : des plaques, jamais une trame).
static func biome_melange(seq: Array, seg0: int, fr: Array, x: float, graine: int, d: Node) -> String:
	var m := melange(fr, x, d)
	if m[0] == "":
		return biome_pur(seq, seg0, x, d)
	var g1 := float(hash([graine, "melange", 1]) % 1000) * 0.01
	var g2 := float(hash([graine, "melange", 2]) % 1000) * 0.01
	var n := 0.5 + 0.5 * (0.6 * sin(x * 0.013 + g1) + 0.4 * sin(x * 0.041 + g2))
	return m[0] if n < float(m[1]) else biome_pur(seq, seg0, x, d)


static func _seg(d: Node) -> int:
	return int(d.generation.get("largeur_segment_px", 480))


# ------------------------------------------------------------------ continents
## [longueur du continent, largeur de l'océan qui le suit à l'est], en segments.
static func dimensions(graine: int, k: int, d: Node) -> Array:
	var c: Dictionary = d.generation["continents"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, "dimensions", k])
	var l := int(d.generation["nombre_segments"]) if k == 0 else rng.randi_range(int(c["longueur_segments"][0]), int(c["longueur_segments"][1]))
	var o := rng.randi_range(int(c["ocean_segments"][0]), int(c["ocean_segments"][1]))
	return [l, o]


## Indice absolu du premier segment du continent k (le continent 0 commence au segment 0).
static func debut_continent(graine: int, k: int, d: Node) -> int:
	var s := 0
	if k > 0:
		for j in range(0, k):
			var dim := dimensions(graine, j, d)
			s += int(dim[0]) + int(dim[1])
	elif k < 0:
		for j in range(k, 0):
			var dim := dimensions(graine, j, d)
			s -= int(dim[0]) + int(dim[1])
	return s


## Un continent et son océan, prêts à greffer. Le continent 0 est validé (lieux clés, gué,
## ressources garanties) ; les autres doivent seulement rester praticables.
static func troncon(graine: int, k: int, d: Node) -> Dictionary:
	var gen: Dictionary = d.generation
	var dim := dimensions(graine, k, d)
	var longueur := int(dim[0])
	var debut := debut_continent(graine, k, d)
	var dernier := {}
	for tentative in int(gen.get("tentatives_max", 32)):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([graine, "monde", k, tentative])
		var depart := int(gen["segment_depart"]) if k == 0 else rng.randi_range(2, longueur - 3)
		var seq := _assembler(rng, d, longueur, depart, k == 0)
		if seq.is_empty():
			continue
		# chaque continent est bordé par la mer : une côte à chaque bout
		var cotes: Array = gen.get("cotes", [])
		if cotes.size() == 2 and seq.size() > 4:
			seq[0] = cotes[0]
			seq[-1] = cotes[1]
		for j in int(dim[1]):
			seq.append(gen["continents"]["segment_ocean"])
		var t := {
			"graine": graine,
			"k": k,
			"tentative": tentative,
			"seg_debut": debut,
			"longueur_continent": longueur,
			"depart": debut + depart,
			"segments": seq,
		}
		t["camp_x"] = (debut + depart) * _seg(d) + _seg(d) / 2
		_hauteurs(graine, t, d)
		_peupler(rng, t, d)
		var rapport := valider(t, d)
		t["rapport"] = rapport
		if rapport["valide"]:
			return t
		dernier = t
	return dernier


# ------------------------------------------------------------------ assemblage
static func _assembler(rng: RandomNumberGenerator, d: Node, n: int, depart: int, depart_impose: bool) -> Array:
	var gen: Dictionary = d.generation
	var couche: String = gen["couche_principale"]
	var candidats := []
	for s in d.segments:
		if s["couche"] == couche and (s["biome"] == gen["biome_depart"] or (not depart_impose and not s["voisins_autorises"].is_empty() and s["biome"] != "transition")):
			candidats.append(s["id"])
	candidats.sort()
	if candidats.is_empty():
		return []
	var seq := []
	seq.resize(n)
	seq[depart] = candidats[rng.randi_range(0, candidats.size() - 1)]
	# autour du départ (continent 0) : paysage ouvert, sans eau qu'on ne traverse pas à pied
	var c: Dictionary = gen["continents"]
	var proches: Dictionary = c.get("abords_depart", {})
	var dmin := int(c.get("eau_bloquante_distance_min_segments", 0))
	for i in range(depart + 1, n):
		var v: Array = _permis(d, d.segments_par_id[seq[i - 1]]["voisins_autorises"], i - depart, depart_impose, proches, dmin)
		if v.is_empty():
			return []
		seq[i] = v[rng.randi_range(0, v.size() - 1)]
	for i in range(depart - 1, -1, -1):
		var precedents := []
		for s in d.segments:
			if s["couche"] == couche and seq[i + 1] in s["voisins_autorises"]:
				precedents.append(s["id"])
		precedents = _permis(d, precedents, depart - i, depart_impose, proches, dmin)
		if precedents.is_empty():
			return []
		seq[i] = precedents[rng.randi_range(0, precedents.size() - 1)]
	return seq


## Segments permis à une distance donnée du départ du continent 0.
static func _permis(d: Node, ids: Array, distance: int, depart_impose: bool, proches: Dictionary, dmin: int) -> Array:
	if not depart_impose:
		return ids
	var res := []
	for id in ids:
		var s: Dictionary = d.segments_par_id[id]
		if distance <= int(proches.get("rayon_segments", 0)) and not (s["biome"] in proches.get("biomes", [])):
			continue
		var lit = lit_de(s, d)
		if distance < dmin and lit != null and lit.get("traversee", "libre") != "libre":
			continue
		res.append(id)
	return res


## Lit d'eau d'un segment : celui du segment, sinon celui de son biome, sinon null.
static func lit_de(s: Dictionary, d: Node):
	if s.has("lit"):
		return s["lit"]
	return d.biomes["biomes"].get(s["biome"], {}).get("lit")


# ------------------------------------------------------------------ relief et eaux
static func _hauteurs(graine: int, t: Dictionary, d: Node) -> void:
	var b: Dictionary = d.biomes
	var seg := _seg(d)
	var pas := int(b["pas_colonne_px"])
	var par_seg := seg / pas
	var seq: Array = t["segments"]
	var debut: int = t["seg_debut"]
	var x_debut := debut * seg
	var col0 := x_debut / pas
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
		var x := float((col0 + c) * pas)
		var v := (1.0 - ph) * bas.get_noise_1d(x) + ph * haut.get_noise_1d(x)
		# les montagnes s'élèvent toujours au-dessus de la plaine (relief positif)
		var s: Dictionary = d.segments_par_id[seq[min(c / par_seg, seq.size() - 1)]]
		var hausse := float(b["biomes"][s["biome"]].get("elevation_px", 0.0))
		h.append(base - lisse[c] * v * 1.3)
		lisse[c] = hausse
	# élévation lissée (montagnes)
	var elev := []
	for c in n_col:
		var somme := 0.0
		var nb := 0
		for k in range(c - demi * 2, c + demi * 2 + 1):
			if k >= 0 and k < n_col:
				somme += lisse[k]
				nb += 1
		elev.append(somme / nb)
	for c in n_col:
		h[c] -= elev[c]
	var eaux := []
	var n_eau := 0
	# lits : gués, mares, rivières, lacs
	for i in seq.size():
		var s: Dictionary = d.segments_par_id[seq[i]]
		var lit = lit_de(s, d)
		if lit == null:
			continue
		var x0 := (debut + i) * seg + int(lit["centre_px"]) - int(lit["largeur_px"]) / 2
		var x1 := x0 + int(lit["largeur_px"])
		var c0 := x0 / pas - col0
		var c1 := x1 / pas - col0
		var bord: float = (h[c0] + h[c1]) / 2.0
		var plat := float(lit.get("fond_plat", 0.0))   # part du lit au fond plat (lacs)
		for c in range(c0, c1 + 1):
			var tt := float(c - c0) / float(c1 - c0)
			var forme := sin(tt * PI)
			if plat > 0.0:
				forme = clampf(forme / (1.0 - plat), 0.0, 1.0)
			h[c] = lerp(h[c], bord, sin(tt * PI)) + forme * float(lit["profondeur_px"])
		var surface: float = bord + float(lit["profondeur_px"]) - float(lit["niveau_eau_px"])
		var e := {"id": "%d:%d" % [t["k"], n_eau], "x0": x0, "x1": x1, "surface": int(round(surface)),
			"type": lit.get("type", "gue"), "traversee": lit.get("traversee", "libre"),
			"embarcations": lit.get("embarcations", []), "milieu": lit.get("milieu", s["biome"]),
			"gue_x": (debut + i) * seg + seg / 2 if lit.get("type", "gue") == "gue" else -1}
		eaux.append(e)
		n_eau += 1
	# mer aux côtes et océan : le sol plonge sous une mer de niveau constant
	var conf_mer: Dictionary = d.generation["mer"]
	var niveau_mer := base + float(conf_mer["niveau_eau_px"])
	var fond_mer := base + float(conf_mer["profondeur_px"])
	var larg := int(conf_mer["largeur_plage_px"])
	var longueur: int = t["longueur_continent"]
	for c in n_col:
		if c / par_seg >= longueur:
			h[c] = fond_mer
	for i: int in [0, longueur - 1]:
		var s: Dictionary = d.segments_par_id[seq[i]]
		if not s.has("large"):
			continue
		var gauche: bool = s["large"] == "gauche"
		var xs := (debut + i) * seg
		var x0 := xs if gauche else xs + seg - larg
		var x1 := x0 + larg
		var c_plage := (x1 if gauche else x0) / pas - col0
		var niveau: float = minf(h[c_plage], niveau_mer - 3.0)
		for c in range(x0 / pas - col0, x1 / pas - col0 + 1):
			if c < 0 or c >= n_col:
				continue
			# distance au rivage, de 0 (plage) à 1 (large)
			var tt := float(abs((col0 + c) * pas - (x1 if gauche else x0))) / float(larg)
			h[c] = lerp(niveau, fond_mer, clampf(tt * 3.0, 0.0, 1.0))
		# la mer de l'est court jusqu'au bout de l'océan (fin du tronçon)
		var fin := x1 if gauche else (debut + seq.size()) * seg
		eaux.append({"id": "%d:%d" % [t["k"], n_eau], "x0": x0, "x1": fin, "surface": int(round(niveau_mer)),
			"type": "mer", "traversee": conf_mer["traversee"], "embarcations": conf_mer["embarcations"],
			"milieu": "mer", "gue_x": -1, "mer": true})
		n_eau += 1
	var entiers := []
	for v in h:
		entiers.append(int(round(v)))
	t["pas_colonne"] = pas
	t["col0"] = col0
	t["hauteurs"] = entiers
	# rives : là où le sol passe sous la surface (on s'arrête au bord de l'eau)
	for e in eaux:
		var rg := float(e["x1"])
		var rd := float(e["x0"])
		var x := float(e["x0"])
		while x <= float(e["x1"]):
			if hauteur_a(t, x) > float(e["surface"]) + 1.0:
				rg = minf(rg, x)
				rd = maxf(rd, x)
			x += 2.0
		e["rive_g"] = int(rg)
		e["rive_d"] = int(rd)
	t["eaux"] = eaux


static func hauteur_a(monde: Dictionary, x: float) -> float:
	var pas: int = monde["pas_colonne"]
	var hs: Array = monde["hauteurs"]
	var u := x / pas - float(monde["col0"])
	u = clampf(u, 0.0, float(hs.size() - 1))
	var c := int(u)
	if c >= hs.size() - 1:
		return hs[-1]
	# interpolation cubique monotone : pentes arrondies, sommets et creux
	# adoucis (pente nulle aux extrêmes), sans jamais dépasser les colonnes
	var y0 := float(hs[max(c - 1, 0)])
	var y1 := float(hs[c])
	var y2 := float(hs[c + 1])
	var y3 := float(hs[min(c + 2, hs.size() - 1)])
	var m1 := _tangente(y0, y1, y2)
	var m2 := _tangente(y1, y2, y3)
	var t := u - c
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y1 + (t3 - 2.0 * t2 + t) * m1 \
		+ (-2.0 * t3 + 3.0 * t2) * y2 + (t3 - t2) * m2


static func _tangente(a: float, b: float, c: float) -> float:
	var d1 := b - a
	var d2 := c - b
	if d1 * d2 <= 0.0:
		return 0.0
	# moyenne harmonique : pas de dépassement (Fritsch-Butland)
	return 2.0 * d1 * d2 / (d1 + d2)


## Étendue d'eau qui couvre x (entre ses rives), ou un dictionnaire vide.
static func eau_a(monde: Dictionary, x: float) -> Dictionary:
	for e in monde.get("eaux", []):
		if x >= float(e["rive_g"]) and x <= float(e["rive_d"]):
			return e
	return {}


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


## Un objet terrestre ne se pose pas dans une eau qu'on ne traverse pas à pied.
static func _dans_eau_profonde(t: Dictionary, x: float, lit_entier := false) -> bool:
	for e in t["eaux"]:
		if e["traversee"] == "libre":
			continue
		if lit_entier and x >= float(e["x0"]) - 16.0 and x <= float(e["x1"]) + 16.0:
			return true
		if x >= float(e["rive_g"]) - 6.0 and x <= float(e["rive_d"]) + 6.0:
			return true
	return false


static func _peupler(rng: RandomNumberGenerator, t: Dictionary, d: Node) -> void:
	var gen: Dictionary = d.generation
	var seg := _seg(d)
	var camp_x: int = t["camp_x"]
	var libre := int(gen["camp_libre_px"]) if t["k"] == 0 else 0
	var objets := []
	var seq: Array = t["segments"]
	var debut: int = t["seg_debut"]
	var fr := frontieres(seq, debut, d)
	for i in seq.size():
		var s: Dictionary = d.segments_par_id[seq[i]]
		for a in s["points_ancrage"]:
			# mélange progressif : près d'une frontière, une part des ancrages prend les règles
			# du biome voisin (n'importe quel type d'ancrage au sol), de plus en plus souvent
			var biome_a: String = s["biome"]
			var voisin := false
			var m := melange(fr, float((debut + i) * seg + int(a["x"])), d)
			if m[0] != "" and rng.randf() < float(m[1]) and a["type"] in d.biomes["melange"].get("types_ancrage", []):
				biome_a = m[0]
				voisin = true
			for tag in a["tags"]:
				for r in d.peuplement:
					if not (biome_a in r["biomes"]) or r["tag"] != tag:
						continue
					if not voisin and r["type"] != a["type"]:
						continue
					if voisin and not (r["type"] in d.biomes["melange"].get("types_ancrage", [])):
						continue
					if r.has("chance") and rng.randf() > float(r["chance"]):
						continue
					var nb := rng.randi_range(int(r["grappe"][0]), int(r["grappe"][1]))
					for k in nb:
						var e := int(r["etalement_px"])
						var x := (debut + i) * seg + int(a["x"]) + (rng.randi_range(-e, e) if e > 0 else 0)
						if t["k"] == 0 and abs(x - camp_x) < max(libre, int(r.get("distance_camp_min_px", 0))):
							continue
						if _dans_eau_profonde(t, x):
							continue
						# altitude au-dessus du niveau de base (px) : la faune de montagne vit en hauteur
						var alt: float = float(d.biomes["hauteur_base_px"]) - hauteur_a(t, x)
						if alt < float(r.get("altitude_min_px", -INF)) or alt > float(r.get("altitude_max_px", INF)):
							continue
						var id := _tirer(rng, r["objets"])
						# prédateurs coupés par réglage (generation.json « predateurs »)
						if not gen.get("predateurs", true) and d.objets.get(id, {}).get("comportement", {}).has("predateur"):
							continue
						objets.append({"id": id, "x": x, "segment": debut + i, "choix": r["objets"]})
	# poissons dans chaque étendue d'eau, espèces selon le milieu
	var conf_poissons: Dictionary = gen.get("poissons", {})
	for e in t["eaux"]:
		var cp: Dictionary = conf_poissons.get(e["milieu"], {})
		if cp.is_empty():
			continue
		var nb := rng.randi_range(int(cp["nombre"][0]), int(cp["nombre"][1]))
		var x_fin: int = mini(int(e["x1"]), int(e["x0"]) + int(cp.get("etendue_max_px", 100000)))
		for k in nb:
			var x := rng.randi_range(int(e["x0"]) + 12, x_fin - 12)
			objets.append({"id": _tirer(rng, cp["especes"]), "x": x, "segment": int(floor(float(x) / seg))})
	objets.sort_custom(func(a, b): return a["x"] < b["x"] or (a["x"] == b["x"] and a["id"] < b["id"]))
	objets = _espacer(rng, objets, d)
	# on boit au bord de l'eau elle-même : un point invisible à chaque rive (data/monde/generation.json « boire »)
	var conf_boire: Dictionary = gen.get("boire", {})
	for e in t["eaux"]:
		var id: String = conf_boire.get("objets", {}).get(e["type"], "")
		if id == "":
			continue
		var rg := float(e["rive_g"])
		var rd := float(e["rive_d"])
		var dans := float(conf_boire.get("dans_l_eau_px", 6))
		var xs: Array = [int((rg + rd) / 2.0)] if rd - rg < 3.0 * dans else [int(rg + dans), int(rd - dans)]
		for x in xs:
			objets.append({"id": id, "x": x, "segment": int(floor(float(x) / seg))})
	if t["k"] == 0:
		_garantir(rng, t, d, objets)
	objets.sort_custom(func(a, b): return a["x"] < b["x"] or (a["x"] == b["x"] and a["id"] < b["id"]))
	# index unique dans tout le monde : rang du tronçon × 100 000 + rang dans le tronçon
	for k in objets.size():
		objets[k].erase("choix")
		objets[k]["index"] = int(t["k"]) * 100000 + k
	t["objets"] = _degager(objets, d)
	# premier plan de cadrage : silhouettes devant le jeu, sans logique
	var cadre := []
	for i in seq.size():
		var biome: String = d.segments_par_id[seq[i]]["biome"]
		for r in d.cadrage:
			if biome in r["biomes"]:
				for k in rng.randi_range(int(r["nombre"][0]), int(r["nombre"][1])):
					cadre.append({"id": _tirer(rng, r["objets"]), "x": (debut + i) * seg + rng.randi_range(0, seg - 1)})
	t["cadrage"] = cadre


## Espacement (data/monde/generation.json, « espacement ») : deux éléments encombrants (arbres,
## rochers, buissons…) ne se posent pas l'un sur l'autre. Pour un rocher, la partie pleine est
## presque tout le cadre (assise) ; pour une plante, le tronc et le cœur du feuillage seulement,
## les ramures pouvant se mêler. Deux éléments IDENTIQUES ne se touchent jamais : leurs cadres
## entiers gardent « ecart_identiques_px » entre eux, sinon on tire une autre variante de la même
## règle (« choix »), et s'il n'y en a pas, le second est retiré (demande d'Axel : plusieurs
## éléments pareils, oui ; côte à côte ou l'un sur l'autre, non). Les objets arrivent triés par x.
## Les animaux, qui bougent, et les petits objets au sol ne comptent que pour la règle des identiques.
## Écart au-delà duquel deux objets ne peuvent plus se toucher (plus que deux des plus larges cadres).
const PORTEE_MAX := 600.0


static func _espacer(rng: RandomNumberGenerator, objets: Array, d: Node) -> Array:
	var conf: Dictionary = d.generation.get("espacement", {})
	if conf.is_empty():
		return objets
	var ecart := float(conf.get("ecart_min_px", 4))
	var marge := float(conf.get("ecart_identiques_px", 12))
	var largeur_min := float(conf.get("largeur_min_px", 14))
	var dims := {}          # id → [largeur du cadre, demi-largeur pleine (0 si non encombrant)]
	var dernier := {}       # id → x du dernier gardé (la liste est triée : c'est le plus proche)
	var pleins := []        # [x, demi-largeur pleine] des encombrants gardés, dans l'ordre
	var res := []
	for o in objets:
		var id: String = o["id"]
		var x := float(o["x"])
		var dim: Array = _dims(dims, id, d, largeur_min)
		if dim.is_empty():
			res.append(o)
			continue
		if dernier.has(id) and x - float(dernier[id]) < float(dim[0]) + marge:
			var autres := []
			for c in o.get("choix", []):
				var cd: Array = _dims(dims, c["id"], d, largeur_min)
				if c["id"] != id and not cd.is_empty() and not (dernier.has(c["id"]) and x - float(dernier[c["id"]]) < float(cd[0]) + marge):
					autres.append(c)
			if autres.is_empty():
				continue
			id = _tirer(rng, autres)
			o["id"] = id
			dim = _dims(dims, id, d, largeur_min)
		var demi := float(dim[1])
		if demi > 0.0:
			var libre := true
			for j in range(pleins.size() - 1, -1, -1):
				var z: Array = pleins[j]
				if x - float(z[0]) > PORTEE_MAX:
					break
				if x - float(z[0]) < demi + float(z[1]) + ecart:
					libre = false
					break
			if not libre:
				continue
			pleins.append([x, demi])
		dernier[id] = x
		res.append(o)
	return res


## Dimensions utiles d'un objet pour l'espacement, mises en cache : [] s'il est mobile.
static func _dims(cache: Dictionary, id: String, d: Node, largeur_min: float) -> Array:
	if not cache.has(id):
		var def: Dictionary = d.objets.get(id, {})
		var w := float(def.get("sprite", {}).get("cadre", [0, 0])[0])
		cache[id] = [] if _mobile(def) else [w, w * 0.5 * assise(def) if w >= largeur_min else 0.0]
	return cache[id]


## Part de la largeur du cadre qui est pleine et repose au sol (« ancrage_sol.assise ») :
## presque tout un rocher, le seul pied d'une plante.
static func assise(def: Dictionary) -> float:
	var roche: bool = def.has("minage") or def.get("categorie", "") == "rocher"
	return float(def.get("ancrage_sol", {}).get("assise", 0.8 if roche else 0.35))


## Animaux, poissons, points où boire et éléments d'arrière-plan (grotte dans le flanc) :
## ils ne gênent personne.
static func _mobile(def: Dictionary) -> bool:
	return def.has("comportement") or def.has("aquatique") or def.get("derriere", false) or def.get("action", "") == "boire"


## Vrai si un objet « id » posé en x toucherait un objet déjà posé : sa partie pleine empiète
## sur celle d'un autre encombrant (« ecart_min_px »), ou son cadre entier sur celui d'un objet
## identique (« ecart_identiques_px »). Pour les garanties, posées après l'espacement.
static func _place_prise(poses: Array, id: String, x: float, d: Node, dims: Dictionary) -> bool:
	var conf: Dictionary = d.generation.get("espacement", {})
	var largeur_min := float(conf.get("largeur_min_px", 14))
	var ecart := float(conf.get("ecart_min_px", 4))
	var marge := float(conf.get("ecart_identiques_px", 12))
	var dim: Array = _dims(dims, id, d, largeur_min)
	if dim.is_empty():
		return false
	var i0 := poses.bsearch_custom(x - PORTEE_MAX, func(p, v): return float(p[0]) < v)
	for j in range(i0, poses.size()):
		var p: Array = poses[j]
		var dx := absf(float(p[0]) - x)
		if float(p[0]) > x + PORTEE_MAX:
			break
		if p[1] == id and dx < float(dim[0]) + marge:
			return true
		var od: Array = _dims(dims, p[1], d, largeur_min)
		if float(dim[1]) > 0.0 and float(od[1]) > 0.0 and dx < float(dim[1]) + float(od[1]) + ecart:
			return true
	return false


## Positions triées [x, id] des objets immobiles, pour _place_prise.
static func _poses(objets: Array, d: Node, dims: Dictionary) -> Array:
	var largeur_min := float(d.generation.get("espacement", {}).get("largeur_min_px", 14))
	var poses := []
	for o in objets:
		if not _dims(dims, o["id"], d, largeur_min).is_empty():
			poses.append([float(o["x"]), o["id"]])
	poses.sort_custom(func(a, b): return a[0] < b[0])
	return poses


## Dégagement : un objet qui déclare « degagement_px » (une entrée de grotte) écarte les autres
## éléments immobiles posés trop près de lui ; les animaux, qui se déplacent, restent.
static func _degager(objets: Array, d: Node) -> Array:
	var zones := []
	for o in objets:
		var r := float(d.objets.get(o["id"], {}).get("degagement_px", 0))
		if r > 0.0:
			zones.append([float(o["x"]), r, o])
	if zones.is_empty():
		return objets
	var res := []
	for o in objets:
		var def: Dictionary = d.objets.get(o["id"], {})
		var garde := true
		if not def.has("comportement") and not def.has("aquatique"):
			for z in zones:
				if z[2] != o and absf(float(o["x"]) - z[0]) < z[1]:
					garde = false
		if garde:
			res.append(o)
	return res


## Garanties autour du camp de départ (continent 0 seulement).
static func _garantir(rng: RandomNumberGenerator, t: Dictionary, d: Node, objets: Array) -> void:
	var gen: Dictionary = d.generation
	var seg := _seg(d)
	var seq: Array = t["segments"]
	var debut: int = t["seg_debut"]
	var depart: int = t["depart"]
	var camp_x: int = t["camp_x"]
	var libre := int(gen["camp_libre_px"])
	var dims := {}
	var poses := _poses(objets, d, dims)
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
		var compte := _compter(objets, g["objet"], depart, rayon, variantes)
		while compte < int(g["minimum"]) and essais < 200:
			essais += 1
			var i := rng.randi_range(max(debut, depart - rayon), min(debut + seq.size() - 1, depart + rayon))
			if abs(i - depart) < dmin:
				continue
			var biome: String = d.segments_par_id[seq[i - debut]]["biome"]
			if not (biome in biomes_ok):
				continue
			var x := i * seg + rng.randi_range(24, seg - 24)
			if abs(x - camp_x) < libre or _dans_eau_profonde(t, x):
				continue
			var id_pose: String = g["objet"]
			if not variantes.is_empty():
				var ok := []
				for v in variantes:
					if biome in d.objets[v].get("biomes", []):
						ok.append(v)
				if ok.is_empty():
					continue
				id_pose = ok[rng.randi_range(0, ok.size() - 1)]
			if _place_prise(poses, id_pose, x, d, dims):
				continue
			objets.append({"id": id_pose, "x": x, "segment": i})
			compte += 1
			if not _dims(dims, id_pose, d, float(gen.get("espacement", {}).get("largeur_min_px", 14))).is_empty():
				var pos := [float(x), id_pose]
				poses.insert(poses.bsearch_custom(float(x), func(p, v): return float(p[0]) < v), pos)


static func _compter(objets: Array, id: String, depart: int, rayon: int, variantes: Array = []) -> int:
	var n := 0
	for o in objets:
		if (o["id"] == id or o["id"] in variantes) and abs(int(o["segment"]) - depart) <= rayon:
			n += 1
	return n


# ------------------------------------------------------------------ validation
## Valide un tronçon (ou le monde de départ, qui a les mêmes clés).
static func valider(t: Dictionary, d: Node) -> Dictionary:
	var gen: Dictionary = d.generation
	var erreurs := []
	var hs: Array = t["hauteurs"]
	var pas: int = t["pas_colonne"]
	var pente_max := int(gen["pente_max_px"])
	# pente partout (le monde entier doit rester praticable)
	for c in hs.size() - 1:
		if abs(hs[c + 1] - hs[c]) > pente_max:
			var x := (int(t["col0"]) + c) * pas
			if not _dans_eau_profonde(t, float(x), true):
				erreurs.append("pente infranchissable en x=%d" % x)
				break
	if int(t.get("k", 0)) != 0:
		return {"valide": erreurs.is_empty(), "erreurs": erreurs}
	var seq: Array = t["segments"]
	var debut: int = t.get("seg_debut", t.get("seg0", 0))
	var depart: int = t.get("depart", int(gen["segment_depart"]))
	if d.segments_par_id[seq[depart - debut]]["biome"] != gen["biome_depart"]:
		erreurs.append("segment de départ hors biome %s" % gen["biome_depart"])
	# lieux clés et distances
	for lieu in gen.get("lieux_cles", []):
		var meilleure := 9999
		if lieu.has("objet"):
			for o in t["objets"]:
				if o["id"] == lieu["objet"]:
					meilleure = min(meilleure, abs(int(o["segment"]) - depart))
		elif lieu.has("ancrage"):
			for i in seq.size():
				for a in d.segments_par_id[seq[i]]["points_ancrage"]:
					if a["type"] == lieu["ancrage"]:
						meilleure = min(meilleure, abs(debut + i - depart))
		if meilleure < int(lieu["distance_min_segments"]) or meilleure > int(lieu["distance_max_segments"]):
			erreurs.append("lieu clé %s à %s segments du départ" % [lieu["id"], str(meilleure) if meilleure < 9999 else "∞"])
	# autour du départ, aucune eau qu'on ne traverse pas à pied : on doit pouvoir explorer
	var dmin := int(gen["continents"].get("eau_bloquante_distance_min_segments", 0))
	for e in t["eaux"]:
		if e["traversee"] == "libre" or e.get("mer", false):
			continue
		var seg_e := int(floor((float(e["x0"]) + float(e["x1"])) / 2.0 / float(_seg(d))))
		if abs(seg_e - depart) < dmin:
			erreurs.append("eau infranchissable (%s) à %d segments du départ" % [e["type"], abs(seg_e - depart)])
	# accessibilité : pente franchissable entre le camp et le gué le plus proche
	var gue_x := -1
	for e in t["eaux"]:
		if int(e["gue_x"]) < 0:
			continue
		if gue_x < 0 or abs(e["gue_x"] - t["camp_x"]) < abs(gue_x - t["camp_x"]):
			gue_x = e["gue_x"]
	if gue_x < 0:
		erreurs.append("aucun gué")
	else:
		var c0 := int(min(gue_x, t["camp_x"])) / pas - int(t["col0"])
		var c1 := int(max(gue_x, t["camp_x"])) / pas - int(t["col0"])
		for c in range(c0, c1):
			if abs(hs[c + 1] - hs[c]) > pente_max:
				erreurs.append("gué inaccessible : pente de %d px en x=%d" % [abs(hs[c + 1] - hs[c]), (int(t["col0"]) + c) * pas])
				break
	for g in gen.get("garanties", []):
		var quoi: String = g.get("objet", g.get("categorie", ""))
		var variantes := []
		if g.has("categorie"):
			for id in d.objets:
				if d.objets[id].get("categorie", "") == quoi:
					variantes.append(id)
		var n := _compter(t["objets"], quoi, depart, int(g["rayon_segments"]), variantes)
		if n < int(g["minimum"]):
			erreurs.append("seulement %d %s près du départ (minimum %d)" % [n, quoi, g["minimum"]])
	return {"valide": erreurs.is_empty(), "erreurs": erreurs}


static func empreinte(monde: Dictionary) -> String:
	var copie = monde.duplicate(true)
	copie.erase("rapport")
	return JSON.stringify(copie).md5_text()
