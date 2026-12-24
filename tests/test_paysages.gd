extends SceneTree
## Eau, plantes, neige et lueur des feux (critique d'Axel du 24/12) :
## - la rive dessinée et l'eau où l'on patauge sont les mêmes : le niveau a le signe de l'eau en chaque sommet ;
## - les espèces de climat marqué restent dans leur climat (generation.json « climat_des_plantes »), loin du
##   départ s'il le faut, et une partie d'avant garde ses plantes ;
## - l'hiver neigeux déclare ses teintes et chaque terrain sa part de tapis ;
## - tous les feux partagent la même lueur, plus douce que les autres lampes.
## Usage : godot --headless --path . -s tests/test_paysages.gd

var _fait := false
var _echecs := 0


func _process(_d: float) -> bool:
	if not _fait:
		_fait = true
		_verifier()
		print("== test_paysages %s ==" % ("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ"))
		quit(1 if _echecs else 0)
	return false


func _dire(ok: bool, quoi: String) -> void:
	print(("ok   " if ok else "ÉCHEC ") + quoi)
	_echecs += 0 if ok else 1


func _verifier() -> void:
	var donnees: Node = root.get_node("Donnees")
	var etat: Node = root.get_node("Etat")
	etat.version_monde = etat.VERSION_MONDE
	var regles: Array = donnees.carte["climat_des_plantes"]["regles"]
	var faux := 0
	var mouilles := 0
	var deplacees := 0
	var marquees := 0
	for graine in [7, 1234]:
		var g = load("res://scripts/generateur_carte.gd").new(graine)
		for c in _morceaux():
			var m: Dictionary = g.morceau(c.x, c.y)
			for k in m["eau"].size():
				mouilles += 1 if m["eau"][k] != 0 else 0
				faux += 1 if (m["eau"][k] != 0) != (m["niveau"][k] > 0.0) else 0
			for o in m["objets"]:
				var espece: String = donnees.objets.get(o["id"], {}).get("espece", o["id"])
				for r in regles.size():
					if not espece in regles[r]["especes"]:
						continue
					marquees += 1
					# une plante est posée à quelques cases du point où son climat a été lu
					var c0 := Vector2i((o["pos"] / g.case_u).floor())
					var ici := false
					for dy in range(-6, 7, 2):
						for dx in range(-6, 7, 2):
							ici = ici or not g.plantes_deplacees(c0.x + dx, c0.y + dy) & (1 << r)
					if not ici:
						deplacees += 1
						print("  ", espece, " ", o["pos"])
	_dire(mouilles > 500 and faux == 0, "le niveau de l'eau suit l'eau (%d sommets mouillés, %d faux)" % [mouilles, faux])
	_dire(marquees > 20 and deplacees == 0, "plantes de climat marqué à leur place (%d vues, %d déplacées)" % [marquees, deplacees])
	etat.version_monde = 2
	_dire(load("res://scripts/generateur_carte.gd").new(7)._marquees.is_empty(), "une partie d'avant garde ses plantes")
	etat.version_monde = etat.VERSION_MONDE

	var hiver: Array = donnees.saisons["saisons"].filter(func(s): return s.get("neige", false))
	_dire(hiver.size() == 1 and hiver[0]["id"] == "hiver", "seul l'hiver est neigeux")
	var sans: Array = donnees.carte["terrains"].filter(func(t): return not t.has("tapis_neige") and not t["id"].begins_with("eau") \
		and not "grotte" in t["id"])
	var connus := {}
	for id in donnees.objets:
		connus[id] = true
		connus[str(donnees.objets[id].get("categorie", ""))] = true
	var inconnus: Array = donnees.saisons["neige"]["toits"].filter(func(t): return not connus.has(t))
	_dire(inconnus.is_empty(), "la neige se pose sur des bâtiments qui existent %s" % [inconnus])
	_dire(sans.size() < donnees.carte["terrains"].size() / 2, "terrains sans tapis de neige : %s" % [sans.map(func(t): return t["id"])])

	var lueur: GDScript = load("res://scripts/lueur.gd")      # chargé ici : les autoloads n'existent pas encore à la compilation
	var halos := {}
	for id in donnees.objets:
		var l: Dictionary = donnees.objets[id].get("lumiere", {})
		if l.is_empty() or not str(l["couleur"]) in donnees.flammes["lueur"]["couleurs"]:
			continue
		var lampe: PointLight2D = lueur.creer(l)
		halos[lampe.color] = true
		if lampe.energy * lampe.texture.gradient.colors[0].a > 0.8 * float(l["energie"]):      # la clarté au centre
			_dire(false, "lueur trop forte : " + id)
		lampe.free()
	_dire(halos.size() == 1, "tous les feux ont la même lueur")


## Le départ (l'origine) et une grille large de morceaux.
func _morceaux() -> Array:
	var res := []
	for y in range(-2, 3):
		for x in range(-2, 3):
			res.append(Vector2i(x, y))
	for y in range(-90, 91, 15):
		for x in range(-90, 91, 15):
			res.append(Vector2i(x, y))
	return res
