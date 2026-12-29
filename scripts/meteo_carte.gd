extends "res://scripts/meteo.gd"
## Météo de la carte vue de dessus : le même temps qu'en vue de côté (Etat.meteo(), data/meteo.json),
## vu d'en haut. Pluie en traits obliques, neige en flocons qui dérivent, ciel assombri, voile de
## brouillard, éclairs d'orage dont la foudre peut embraser un arbre proche. La pluie et la neige ne
## tombent que là où le biome a ce temps-là (rien au désert voisin).

var _biomes_vus: Dictionary = {}     # case de 64 unités -> biome (oublié à chaque image)
var frappes := 0                     # éclairs depuis le début : la vue 3D les montre à sa façon
var arbre_frappe := Vector2.INF      # où le dernier est tombé, s'il a touché un arbre
var _vers_flaque := 0.0              # temps depuis la dernière flaque formée


func configurer(m: Node, c: Node) -> void:
	monde = m
	cycle = c
	z_index = 60                     # au-dessus des objets, sous l'interface
	_id = Etat.meteo().get("id", "")
	_t_prec = Etat.temps_jeu
	_bruit.seed = hash([Etat.graine, "vent"])
	_bruit.frequency = 1.0


func _process(delta: float) -> void:
	if monde.heros:
		Etat.biome_ici = monde.biome_climat_a(monde.heros.position)
	var m := Etat.meteo()
	if m["id"] != _id:
		_id = m["id"]
		if Etat.en_cours and Etat.temps_jeu > 1.0 and m.get("message", "") != "":
			Etat.dire(m["message"])
		Etat.signaler("meteo_" + _id)
	if cycle:
		cycle.teinte_meteo = Color.WHITE.lerp(Color.html("#" + m.get("teinte", "ffffff")), float(m["force"]))
		cycle.eclair = _eclair
	_eclair = max(0.0, _eclair - delta * 4.0)
	_souffler(m, delta)
	_foudre(m)
	_flaques(delta)
	_t_prec = Etat.temps_jeu
	if monde.vue3d == null or not monde.vue3d.active:
		queue_redraw()


## Coup de foudre : l'éclair illumine tout ; parfois il frappe un arbre près du personnage et y
## allume un feu (data/meteo.json, orage.foudre).
func _frapper(f: Dictionary, g: int) -> void:
	var vue := _vue()
	_eclair = 1.0
	frappes += 1
	arbre_frappe = Vector2.INF
	_eclair_x = vue.position.x + float((g / 1000) % 1000) / 1000.0 * vue.size.x
	_eclair_y = vue.position.y + vue.size.y * (0.4 + 0.3 * float((g / 3) % 100) / 100.0)
	Sons.moment("foudre")
	var chance := float((g / 7) % 100) / 100.0
	if Etat.jour < int(f.get("jour_min", 0)):
		chance = 1.0             # les premiers jours, l'orage gronde sans rien embraser
	if chance >= float(f.get("chance_arbre", 0.5)) or monde.heros == null:
		return
	var centre: Vector2 = monde.heros.position
	var arbres := []
	for o in monde._tous():
		if is_instance_valid(o) and o.has_method("maj_saison") and not o.epuise and not o.en_feu() and o.def.get("categorie", "") == "arbre" \
				and o.position.distance_to(centre) <= float(f.get("portee_px", 200)):
			arbres.append(o)
	if arbres.is_empty():
		return
	arbres.sort_custom(func(a, b): return a.index < b.index)
	var cible: Node = arbres[(g / 13) % arbres.size()]
	_eclair_x = cible.position.x
	_eclair_y = cible.position.y
	arbre_frappe = cible.position
	var id: String = f.get("objet", "feu_camp")
	var pos: Vector2 = cible.position + Vector2(0, 6)
	var deja: Node = monde.objet_place_proche(id, pos, 60.0)
	if deja != null and not deja.eteint:
		return
	# l'arbre s'embrase (data/flammes.json « incendie_arbre ») ; ses braises restent ensuite à son pied
	var inc: Dictionary = Donnees.flammes.get(str(f.get("incendie", "")), {})
	if not inc.is_empty() and cible.has_method("embraser"):
		cible.embraser(inc)
	else:
		pos = monde.au_sec(pos, 48.0)
		if pos != Vector2.INF:
			monde.placer_objet(id, pos)
	Etat.dire(f.get("message", ""))
	Etat.signaler(f.get("evenement", "foudre_tombee"))


## Sous une pluie forte, des flaques se forment autour du personnage puis sèchent (traces
## persistantes, data/carte/generation.json « flaques »). Emplacements tirés de la graine et du
## temps de jeu : une même partie revoit les mêmes flaques.
func _flaques(delta: float) -> void:
	var f: Dictionary = Donnees.carte.get("flaques", {})
	if f.is_empty() or monde.heros == null or monde.traces == null:
		return
	var m := Etat.meteo(monde.biome_climat_a(monde.heros.position))
	if not str(m.get("id", "")) in f.get("meteo", []) or float(m.get("force", 0.0)) < float(f.get("force_min", 0.6)):
		_vers_flaque = 0.0
		return
	_vers_flaque += delta
	if _vers_flaque < float(f.get("intervalle_s", 2.5)):
		return
	_vers_flaque = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "flaque", int(Etat.temps_jeu * 10.0)])
	for _essai in 4:
		var a := rng.randf() * TAU
		var r := rng.randf_range(float(f.get("rayon_min_u", 40)), float(f.get("rayon_max_u", 220)))
		var p: Vector2 = (monde.heros.position + Vector2(cos(a), sin(a) * 0.7) * r).round()
		if monde.flaque_possible(p) and _tombe_ici(p, "pluie"):
			monde.traces.ajouter("flaque", p.x, 0.0, p.y)
			return


## Le temps tombe-t-il en p ? Seulement si le biome de p a le même type de précipitation.
func _tombe_ici(p: Vector2, type: String) -> bool:
	var k := Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))
	if not _biomes_vus.has(k):
		var b: String = monde.biome_climat_a(Vector2(k) * 64.0 + Vector2(32, 32))
		_biomes_vus[k] = Etat.meteo(b).get("precipitation", {}).get("type", "") == type
	return _biomes_vus[k]


func _draw() -> void:
	_biomes_vus.clear()
	var m := Etat.meteo()
	var force := float(m["force"])
	var vue := _vue()
	# brouillard : un voile pâle sur toute la vue
	var b: Dictionary = m.get("brouillard", {})
	if not b.is_empty() and force > 0.0:
		var voile := Donnees.couleur("ciel_4")
		voile.a = (1.0 - float(b.get("milieu", 1.0))) * 0.6 * force
		draw_rect(vue.grow(4.0), voile)
	var p: Dictionary = m.get("precipitation", {})
	if not p.is_empty() and force > 0.0:
		var type: String = p.get("type", "pluie")
		var neige := type == "neige"
		# vue de dessus : on voit tomber plus de gouttes à la fois (toute la profondeur du sol)
		var nb := int(float(p.get("gouttes", 100)) * 1.6 * force * clampf(vue.get_area() / (480.0 * 270.0), 0.5, 2.0))
		var traits := PackedVector2Array()
		var col := Donnees.couleur(p.get("couleur", "ciel_2"))
		col.a = 0.9 if neige else float(p.get("opacite", 0.7))
		if not neige:                      # le ciel couvert ternit tout : la pluie reste claire
			col = Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, col.a)
		var v := float(p.get("vitesse", 200)) * (0.5 if neige else 0.8)
		var vent := float(p.get("vent", 0))
		var t := Etat.temps_jeu
		var h := vue.size.y + 40.0
		var w := vue.size.x + 40.0
		for i in nb:
			var g := hash([i, "goutte"])
			var vi := v * (0.8 + 0.4 * float(g % 100) / 100.0)
			var y := fposmod(float(g % 997) * 1.7 + vi * t, h) + vue.position.y - 20.0
			var x := fposmod(float((g / 997) % 2000) + vent * t * (vi / v), w) + vue.position.x - 20.0
			if neige:
				x += sin(t * 1.5 + float(g % 31)) * 3.0
			var q := Vector2(round(x * 2.0) / 2.0, round(y * 2.0) / 2.0)
			if not _tombe_ici(q, type):
				continue
			if neige:
				var taille: float = [1.5, 1.0, 1.0, 0.5][g % 4]
				draw_rect(Rect2(q, Vector2(taille, taille)), col)
			else:
				# trait fin penché par le vent, plus long sous l'averse
				traits.append(q)
				traits.append(q - Vector2(vent / v * 0.8, 1.0) * float(p.get("trait_u", 5.0)) * (0.7 + 0.6 * float(g % 7) / 6.0))
		if not neige:
			# les gouttes qui s'écrasent : deux éclats, un cinquième de seconde
			for i in nb / 3:
				var g := hash([i, int(t * 5.0 + float(i) * 0.37), "impact"])
				var q := vue.position + Vector2(float(g % 1999) / 1999.0, float((g / 1999) % 1999) / 1999.0) * vue.size
				q = (q * 2.0).round() / 2.0
				if _tombe_ici(q, type):
					traits.append_array([q, q + Vector2(-1.5, -1.5), q + Vector2(1, 0), q + Vector2(2.5, -1.5)])
			if not traits.is_empty():
				draw_multiline(traits, col, 0.5)      # d'un seul coup : une averse ne coûte presque rien
	if _eclair > 0.6:
		_dessiner_eclair_carte()


## Éclair vu d'en haut : une ligne brisée claire qui descend du haut de la vue vers le point frappé.
func _dessiner_eclair_carte() -> void:
	var vue := _vue()
	var col := Donnees.couleur("ciel_4")
	var x := _eclair_x
	var y := vue.position.y
	var k := 0
	while y < _eclair_y:
		var g := hash([int(_eclair_x), k])
		var dx := float(g % 5) - 2.0
		for s in 8:
			draw_rect(Rect2(round(x), round(y) + 0.5 * s, 0.5, 0.5), col)
		x += dx
		y += 4.0
		k += 1
