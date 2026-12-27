extends "res://tests/test_theatre.gd"
## Le siège plus riche (idée 7, Axel, 26/12) : échelles qu'on dresse, qu'on grimpe et qu'on renverse, porte ouverte de
## l'intérieur, catapulte. La mise en place est celle de tests/test_theatre.gd.
## Usage : godot --headless --path . -s tests/test_siege.gd


func _essais(d: Node, cle: String) -> void:
	var x: Dictionary = await rejoindre(d, cle, "piller", 20, 10)
	var champ: Node2D = d.troupe.bataille
	var c: RefCounted = champ.combat
	x["siege"]["pense"] = 1.0e6
	x["siege"]["sortie"] = -1.0
	c.poser_le_camp(c.sol.pres(Vector2(x["scene"]["x"], x["scene"]["y"]), 0))
	verifier(not c.constructible("echelles"), "pas d'échelle sans campement")
	c.b["camp"]["u"] = 0.98
	await vivre(d, 12.0)
	await _echelles(d, x, champ, c)
	await _lance_pierre(d, x, champ, c, "catapulte")
	await _bombarde(d, x, champ, c)


## Ceux d'en face ne bougent pas du cœur du village.
func _au_coeur(c: RefCounted, x: Dictionary, sauf: Array = []) -> void:
	for h in c.camp(1):
		if not h in sauf:
			h.merge({"x": x["scene"]["vx"], "y": x["scene"]["vy"], "q": "tenir", "m": 100.0}, true)
			c.vif(int(h["i"]))["cible"] = 0


func _echelles(d: Node, x: Dictionary, champ: Node2D, c: RefCounted) -> void:
	var en: Node = _partie.monde.enceinte
	var e: Dictionary = c.conf()["echelles"]
	var tous: String = ",".join(c.camp(0).map(func(h): return str(int(h["i"]))))
	var dehors := Vector2(x["scene"]["x"], x["scene"]["y"])
	var pan := ""
	var porte := ""
	for k in en.murs:
		if en.murs[k]["porte"] and c.sol.cadre.has_point(k_centre(k)):
			porte = "m:" + str(k)
		elif not c.appui("m:" + str(k)).is_empty() and (pan == "" or k_centre(k).distance_to(dehors) < c.ouvrage(pan)["p"].distance_to(dehors)):
			pan = "m:" + str(k)
	verifier(pan != "" and c.appui(porte).is_empty() and c.appui_pres_de(porte).is_empty(), "une échelle s'appuie au mur, jamais à la porte")
	verifier(not d.diriger("cite", tous, "dresser:" + pan), "sans échelle, rien à dresser")
	verifier(d.diriger("cite", tous, "echelles") and not d.diriger("cite", tous, "belier"), "un seul chantier à la fois")
	for i in 60:
		if int(c.b["stock"]) > 0:
			break
		await vivre(d, 1.0)
	verifier(int(c.b["stock"]) == int(e["lot"]), "deux échelles prêtes")
	await images(8)
	var com: Node = _partie.hud.commandement
	com._geste_loin("echelles")
	verifier(com._dresser and "2" in com._boutons_loin["echelles"].text, "le bouton les compte et demande où en dresser une")
	c.brume.connus.fill(255)                     # le mur a été vu
	com.envoyer(c.ouvrage(pan)["p"] + Vector2(0, -16))
	verifier(c.b["echelles"].size() == 1 and int(c.b["stock"]) == 1 and not com._dresser, "toucher le mur suffit : deux hommes l'y portent")
	var la: Vector2 = c._en_bas_dedans(c.b["echelles"][0])
	var eux: Array = c.camp(1).filter(func(h): return not h["ty"] in ["chef", "arc"]).slice(0, 2)
	for i in 120:                                # deux des leurs attendent derrière le mur
		_au_coeur(c, x, eux)
		if float(c.b["echelles"][0]["u"]) >= 1.0:
			break
		for h in eux:
			h.merge({"x": la.x, "y": la.y, "ox": la.x, "oy": la.y, "v": 1.0, "m": 100.0}, true)
		await vivre(d, 1.0)
	c.b["echelles"][0]["libre"] = 1.0e9           # personne n'y monte encore
	verifier(float(c.b["echelles"][0]["u"]) >= 1.0 and champ._echelles.size() == 1, "elle se dresse contre le mur")
	for i in 25:
		if c.b["echelles"].is_empty():
			break
		_au_coeur(c, x, eux)
		await vivre(d, 1.0)
	verifier(c.b["echelles"].is_empty() and c.camp(0).filter(func(h): return c.sol.dedans(C.lieu(h))).size() == 0, "ils la renversent avant que personne ne passe")
	for h in c.camp(0):
		h["m"] = 100.0
	c.b["murs"].clear()
	c.ordonner(c.camp(0).map(func(h): return h["i"]), "aller", c.sol.pres(dehors, 0))
	verifier(c.dresser(c.camp(0).map(func(h): return h["i"]), pan), "on dresse l'autre")
	var haut := 0.0
	var n := 0
	for i in 160:                                # personne pour la garder, cette fois
		_au_coeur(c, x)
		await vivre(d, 1.0)
		for h in c.camp(0):
			haut = maxf(haut, float(c.vif(int(h["i"]))["leve"]))
		n = c.camp(0).filter(func(h): return c.sol.dedans(C.lieu(h))).size()
		if n >= 3:
			break
	verifier(haut > float(e["haut_u"]) * 0.6, "ils grimpent jusqu'aux pointes (%.0f)" % haut)
	verifier(n >= 3 and not c.sol.perce, "ils sont %d dans la place, le mur debout" % n)
	verifier(c.camp(0).all(func(h): return C.grimpe(h) or not c.sol.dedans(C.lieu(h))), "ni chevaux ni engins")
	var copie: Dictionary = JSON.parse_string(JSON.stringify(c.b))
	verifier(C.new(copie, c.sol).echelle("e:%d" % int(c.b["echelles"][0]["i"])).get("u", 0.0) >= 1.0, "une partie rouverte retrouve son échelle")
	# --- de l'intérieur, la porte s'ouvre vite
	var trois: Array = c.camp(0).filter(func(h): return c.sol.dedans(C.lieu(h))).map(func(h): return h["i"])
	c.ordonner(trois, "abattre", Vector2.INF, 0, true, porte)
	var t := 0
	while not c.ouvrage(porte).is_empty() and t < 90:
		_au_coeur(c, x)
		await vivre(d, 1.0)
		t += 1
	verifier(c.ouvrage(porte).is_empty() and c.sol.perce, "de l'intérieur, ils ôtent la barre de la porte (%d s)" % t)


## La bombarde part avec la poudre de la réserve, et vaut mieux que la catapulte contre un rempart.
func _bombarde(d: Node, x: Dictionary, champ: Node2D, c: RefCounted) -> void:
	var etat: Node = root.get_node("Etat")
	var g: RefCounted = d.guerre
	var avant: float = g.tient_encore()
	root.get_node("Technologies").etats["poudre_noire"]["etat"] = "maitrisee"
	etat.reserve.erase("poudre_noire")
	verifier(not g.sait("bombarde") and is_equal_approx(g.tient_encore(), avant), "sans poudre, pas de bombarde")
	etat.reserve["poudre_noire"] = 4
	verifier(g.sait("bombarde") and g.tient_encore() < avant, "avec sa poudre, leur rempart vaut moins dans l'annonce")
	await _lance_pierre(d, x, champ, c, "bombarde")
	verifier(int(etat.reserve.get("poudre_noire", 0)) == 1 and not c.constructible("bombarde"), "elle prend trois poudres, et il n'en reste pas assez pour une autre")


## Une catapulte ou une bombarde demande son savoir ; elle abat un pan de mur sans s'approcher.
func _lance_pierre(d: Node, x: Dictionary, champ: Node2D, c: RefCounted, quoi: String) -> void:
	c.ordonner(c.camp(0).map(func(h): return h["i"]), "repli", Vector2(c.b["camp"]["x"], c.b["camp"]["y"]))
	verifier(not c.charpenter(quoi), "pas d'engin sans son savoir")
	c.b["engins"].append(quoi)
	verifier(c.charpenter(quoi), "avec lui, on la charpente")
	c.b["chantier"]["u"] = 0.98
	for i in 60:
		if c.engins(quoi) > 0:
			break
		_au_coeur(c, x)
		await vivre(d, 1.0)
	verifier(c.engins(quoi) == 1 and root.get_node("Etat").evenements_vus.has(quoi + "_batie"), "elle sort du campement")
	if c.engins(quoi) == 0:
		return
	var h: Dictionary = c.b["hommes"].filter(func(y): return y["ty"] == quoi)[0]
	var m: Dictionary = c.sol.mur_pres_de(C.lieu(h), 900.0)
	var pan := "m:" + str(m["k"])
	c.ordonner([h["i"]], "abattre", Vector2.INF, 0, true, pan)
	var t := 0
	while not c.ouvrage(pan).is_empty() and t < 150:
		_au_coeur(c, x)
		await vivre(d, 1.0)
		t += 1
	verifier(c.ouvrage(pan).is_empty() and C.lieu(h).distance_to(k_centre(m["k"])) > 120.0, "%s : ses pierres abattent un pan, de loin (%d s, à %.0f)" % [quoi, t, C.lieu(h).distance_to(k_centre(m["k"]))])
