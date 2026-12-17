extends SceneTree
## Valide la génération du monde sur une plage de graines.
## Usage : godot --headless --path . -s tests/test_seeds.gd -- [premiere_graine] [nombre]
## Vérifie : lieux clés présents et à bonne distance, gué accessible, pentes praticables,
## ressources garanties près du départ, déterminisme (même graine = même monde).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var premiere := int(args[0]) if args.size() > 0 else 1
	var nombre := int(args[1]) if args.size() > 1 else 300
	var d = load("res://scripts/donnees.gd").new()
	d.charger()
	var echecs := 0
	var retentes := 0
	for g in range(premiere, premiere + nombre):
		var m := GenerateurMonde.generer(g, d)
		if m.is_empty() or not m["rapport"]["valide"]:
			echecs += 1
			print("ÉCHEC graine %d : %s" % [g, m.get("rapport", {}).get("erreurs", ["vide"])])
			continue
		if m["tentative"] > 0:
			retentes += 1
		var m2 := GenerateurMonde.generer(g, d)
		if GenerateurMonde.empreinte(m) != GenerateurMonde.empreinte(m2):
			echecs += 1
			print("ÉCHEC graine %d : génération non déterministe" % g)
	var a := GenerateurMonde.empreinte(GenerateurMonde.generer(premiere, d))
	var b := GenerateurMonde.empreinte(GenerateurMonde.generer(premiere + 1, d))
	if a == b:
		echecs += 1
		print("ÉCHEC : deux graines différentes donnent le même monde")
	print("%d graines testées, %d échecs, %d ont demandé plusieurs tentatives d'assemblage" % [nombre, echecs, retentes])
	d.free()
	quit(1 if echecs > 0 else 0)
