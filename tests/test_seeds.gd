extends SceneTree
## Valide la génération du monde sur une plage de graines.
## Usage : godot --headless --path . -s tests/test_seeds.gd -- [premiere_graine] [nombre]
## Vérifie : lieux clés présents et à bonne distance, gué accessible, pentes praticables,
## ressources garanties près du départ, déterminisme (même graine = même monde).
## Ce générateur est celui de l'ancien monde latéral, qui n'est plus joué (CLAUDE.md §5) : depuis le
## 21/12, 60 graines par défaut (au lieu de 300, 9 min 20 de suite) et le déterminisme sur les 20
## premières ; le monde joué, la carte vue de dessus, a ses propres tests (test_carte…).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var premiere := int(args[0]) if args.size() > 0 else 1
	var nombre := int(args[1]) if args.size() > 1 else 60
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
		if g >= premiere + 20:
			continue
		var m2 := GenerateurMonde.generer(g, d)
		if GenerateurMonde.empreinte(m) != GenerateurMonde.empreinte(m2):
			echecs += 1
			print("ÉCHEC graine %d : génération non déterministe" % g)
	# continents voisins (monde sans fin) : praticables, et identiques quel que soit l'ordre de génération
	var continents := 0
	for g in range(premiere, premiere + mini(nombre, 25)):
		var m := GenerateurMonde.generer(g, d)
		for sens in [1, 1, 1, -1, -1, -1]:
			GenerateurMonde.etendre(m, d, sens)
		for k in range(-3, 4):
			if k == 0:
				continue
			continents += 1
			var t := GenerateurMonde.troncon(g, k, d)
			if not t["rapport"]["valide"]:
				echecs += 1
				print("ÉCHEC graine %d continent %d : %s" % [g, k, t["rapport"]["erreurs"]])
			var debut: int = t["seg_debut"] - int(m["seg0"])
			if m["segments"].slice(debut, debut + t["segments"].size()) != t["segments"]:
				echecs += 1
				print("ÉCHEC graine %d continent %d : différent selon l'ordre de génération" % [g, k])
	print("%d continents voisins vérifiés" % continents)
	var a := GenerateurMonde.empreinte(GenerateurMonde.generer(premiere, d))
	var b := GenerateurMonde.empreinte(GenerateurMonde.generer(premiere + 1, d))
	if a == b:
		echecs += 1
		print("ÉCHEC : deux graines différentes donnent le même monde")
	print("%d graines testées, %d échecs, %d ont demandé plusieurs tentatives d'assemblage" % [nombre, echecs, retentes])
	d.free()
	quit(1 if echecs > 0 else 0)
