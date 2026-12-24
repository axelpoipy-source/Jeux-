extends SceneTree
## De grands pays (demande d'Axel, 24/12 : « que les biomes soient bien plus grands ») : on compare la
## longueur qu'il faut marcher pour traverser un biome dans un monde neuf et dans un monde d'avant
## (version 3), et l'on vérifie que ce qui fait avancer reste à portée : l'eau, le cuivre, l'étain, le fer.
## Une partie d'avant garde son monde.
## Usage : godot --headless --path . -s tests/test_biomes_larges.gd

const GRAINES := [1, 4, 7, 11]
const RAYON := 600       # cases autour de l'origine
const PAS := 8
const FILONS := ["filon_cuivre", "filon_etain", "filon_fer"]
const LOIN_MAX := 1000.0 # cases, l'eau à contourner comptée : moins de cinq minutes de marche
var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _initialize() -> void:
	await process_frame
	var etat := root.get_node("Etat")
	var Gen: GDScript = load("res://scripts/generateur_carte.gd")
	var rencontres: Array = root.get_node("Donnees").carte["rencontres"]["groupes"]
	var total := {3: 0.0, 4: 0.0}
	var vus := {}
	for g in GRAINES:
		etat.version_monde = 3
		var avant := _longueur(Gen.new(g), {})
		etat.version_monde = etat.VERSION_MONDE
		var gen = Gen.new(g)
		var apres := _longueur(gen, vus)
		total[3] += avant
		total[4] += apres
		print("monde %d : %d cases d'un bout à l'autre d'un biome, %d avant" % [g, apres, avant])
		var d := _depart(gen)
		for f in rencontres:
			if not f["id"] in FILONS:
				continue
			var p: Dictionary = gen.plus_proche(f, d)
			verifier(not p.is_empty() and p["note"] / gen.case_u < LOIN_MAX,
				"monde %d : %s à %s cases du départ" % [g, f["id"], roundi(p["note"] / gen.case_u) if not p.is_empty() else "?"])
	verifier(total[4] > 2.3 * total[3], "les biomes sont bien plus grands (%.1f fois)" % (total[4] / total[3]))
	for b in ["plaine", "foret", "marais", "savane", "desert", "toundra", "collines", "montagne", "mer"]:
		verifier(vus.has(b), "on trouve toujours : " + b)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


## Longueur moyenne (en cases, pesée par la longueur) des traversées d'un biome de terre, d'ouest en est ;
## rivières et lacs ne coupent pas un biome.
func _longueur(gen, vus: Dictionary) -> float:
	var somme := 0.0
	var carres := 0.0
	for j in range(-RAYON, RAYON, PAS * 3):
		var ici := ""
		var l := 0
		for i in range(-RAYON, RAYON + PAS, PAS):
			var s: Array = gen.sommet_brut(i, j) if i < RAYON else [0, "", ""]
			if s[2] in ["riviere", "fleuve", "douce"]:
				l += PAS
				continue
			if s[1] != ici:
				if ici != "" and ici != "mer":
					somme += l
					carres += l * l
				vus[ici] = true
				ici = s[1]
				l = 0
			l += PAS
	return carres / maxf(1.0, somme)


## La prairie ou la forêt la plus proche de l'origine (le vrai départ demande en plus l'eau et une grotte).
func _depart(gen) -> Vector2:
	for r in range(0, 600, 6):
		for k in maxi(1, r):
			var p := Vector2.from_angle(TAU * k / maxf(1.0, r)) * r
			if gen.sommet_brut(roundi(p.x), roundi(p.y))[1] in ["plaine", "foret"]:
				return p * gen.case_u
	return Vector2.ZERO
