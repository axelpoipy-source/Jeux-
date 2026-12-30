extends SceneTree
## Validation visuelle automatique des assets (CLAUDE.md §6) :
## dimensions sur la grille de 4 px, couleurs dans la palette de l'âge (préhistoire, plus la famille propre d'un âge suivant pour les
## assets que sa palette liste), fond transparent
## (aucun pixel semi-transparent), couleurs du feu réservées aux assets autorisés.
## Usage : godot --headless --path . -s tests/test_assets.gd

var erreurs := []


func _initialize() -> void:
	var f := FileAccess.open("res://data/palettes/prehistoire.json", FileAccess.READ)
	var pal: Dictionary = JSON.parse_string(f.get_as_text())
	var autorisees := {}
	var feu := {}
	for nom in pal["couleurs"]:
		var c: String = pal["couleurs"][nom].to_lower()
		autorisees[c] = true
		if nom in pal["reservees_feu"]:
			feu[c] = true
	# palettes des âges suivants : leurs couleurs propres ne sont permises qu'aux assets qu'elles
	# listent (« assets »), en plus de toute la palette de la préhistoire
	var par_asset := {}
	for fichier in DirAccess.get_files_at("res://data/palettes"):
		if not fichier.ends_with(".json") or fichier == "prehistoire.json":
			continue
		var pa: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/palettes/" + fichier))
		for rel in pa.get("assets", []):
			if not par_asset.has(rel):
				par_asset[rel] = {}
			for nom in pa["couleurs"]:
				par_asset[rel][pa["couleurs"][nom].to_lower()] = true
	var n := 0
	for chemin: String in _lister("res://assets"):
		n += 1
		var rel: String = chemin.trim_prefix("res://assets/")
		if rel.begins_with("shaders/relief/") or rel.begins_with("modeles/"):
			continue                     # les matières peintes de la 3D : lisses, sans grille ni palette (docs/passage-3d.md)
		var img := Image.load_from_file(ProjectSettings.globalize_path(chemin))
		if img.get_width() % 4 != 0 or (img.get_height() % 4 != 0 and not rel.begins_with("backgrounds/")):
			erreurs.append("%s : %dx%d hors grille de 4 px" % [rel, img.get_width(), img.get_height()])
		img.convert(Image.FORMAT_RGBA8)
		var vues := {}
		# quatre octets d'un coup, chaque suite de pixels pareils une seule fois : les grandes planches vont vite
		var pixels := img.get_data().to_int32_array()
		var teintes := {}
		var avant := 0
		for i in pixels.size():
			var v := pixels[i]
			if v != avant:
				avant = v
				if not teintes.has(v):
					teintes[v] = i
		for v: int in teintes:
			var a := (v >> 24) & 255
			if a == 0:
				continue
			if a != 255:
				erreurs.append("%s : pixel semi-transparent en %d,%d" % [rel, teintes[v] % img.get_width(), teintes[v] / img.get_width()])
				continue
			vues["%02x%02x%02x" % [v & 255, (v >> 8) & 255, (v >> 16) & 255]] = true
		for c in vues:
			if not autorisees.has(c) and not par_asset.get(rel, {}).has(c):
				erreurs.append("%s : couleur #%s hors palette" % [rel, c])
			elif feu.has(c) and not (rel in pal["assets_feu_autorises"]):
				erreurs.append("%s : couleur du feu #%s interdite ici" % [rel, c])
	# toute image nommée dans data/ (feuille d'un sprite, icône) doit exister : un .png renommé
	# laissait des objets invisibles sur la carte (céréales sauvages, joncs… le 19/12)
	for chemin: String in _lister_json("res://data"):
		var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		_images_nommees(d, chemin.trim_prefix("res://"))
	for e in erreurs:
		print("ÉCHEC " + e)
	print("%d assets vérifiés, %d erreur(s)." % [n, erreurs.size()])
	quit(1 if erreurs.size() > 0 else 0)


func _lister(dossier: String) -> Array:
	var res := []
	var dir := DirAccess.open(dossier)
	for sous in dir.get_directories():
		res.append_array(_lister(dossier + "/" + sous))
	for fichier in dir.get_files():
		if fichier.ends_with(".png"):
			res.append(dossier + "/" + fichier)
	return res


func _lister_json(dossier: String) -> Array:
	var res := []
	var dir := DirAccess.open(dossier)
	for sous in dir.get_directories():
		res.append_array(_lister_json(dossier + "/" + sous))
	for fichier in dir.get_files():
		if fichier.ends_with(".json"):
			res.append(dossier + "/" + fichier)
	return res


func _images_nommees(x, fichier: String) -> void:
	if x is Dictionary:
		for k in x:
			var v = x[k]
			if k in ["feuille", "icone"] and v is String and v.ends_with(".png"):
				# les gens de la cinématique, filmés en 3D, n'ont que leur image lisse
				if not FileAccess.file_exists("res://assets/" + v) and not FileAccess.file_exists("res://assets/lisse/%s.lisse" % str(v).get_basename()):
					erreurs.append("%s : image introuvable %s" % [fichier, v])
			else:
				_images_nommees(v, fichier)
	elif x is Array:
		for v in x:
			_images_nommees(v, fichier)
