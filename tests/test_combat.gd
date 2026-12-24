extends SceneTree
## Chasse et combat naturels (Axel, 23/12 : « pas agréable et pas naturelle »), joués comme le ferait un
## joueur : un seul toucher mène l'approche à pas lents, le bond, le coup porté au bon instant, la
## poursuite et le dépeçage ; la bête lève la tête, sursaute, s'essouffle, fonce tout droit (un pas de
## côté l'évite), tombe et reste au sol ; on se bat contre un prédateur, qui peut manquer son bond.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_combat.gd [-- dossier] (avec un dossier et
## un affichage : captures).
var _p: Node
var _ok := true
var _n := 0
var E: Node
var D: Node
var _dossier := ""
var _lieu := Vector2.ZERO


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_combat_test.json"
	E.effacer_sauvegarde()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
		DirAccess.make_dir_recursive_absolute(_dossier)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _v(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _process(_d: float) -> bool:
	if paused and _p.hud and _n > 0:
		_p.hud.fermer_panneau()
	return false


## Attend une condition, au plus s secondes de jeu ; renvoie le temps passé (INF : jamais venue).
func _attendre(cond: Callable, s: float) -> float:
	var t := 0.0
	while t < s:
		if cond.call():
			return t
		await process_frame
		t += root.get_process_delta_time()
	return INF


func _photo(nom: String) -> void:
	if _dossier != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_dossier + "/" + nom + ".png")


## Un grand pré dégagé, sans bêtes ni obstacles autour du meneur.
func _pre() -> void:
	for o in _p.monde.autour(_lieu, 520.0):
		if is_instance_valid(o) and o.is_inside_tree() and o.cle != "":
			o.visible = false
			o.rayon_solide = 0.0
			o.process_mode = Node.PROCESS_MODE_DISABLED
			o.epuise = true
			o.restes = 0
	_p.humain.position = _lieu
	_p.humain.annuler()
	E.membre(_p.humain.membre_id)["besoins"]["sante"] = 100.0
	E.etat_tribu = 100.0


func _bete(id: String, dx: float) -> Node:
	var o = _p.monde.placer_objet(id, _lieu + Vector2(dx, 0))
	o._rng.seed = 5
	return o


func _heure(h: float) -> void:
	var duree: float = float(D.population["tribu"]["duree_jour_s"])
	E.temps_jeu = floor(E.temps_jeu / duree) * duree + h * duree


func _sante() -> float:
	return float(E.membre(_p.humain.membre_id)["besoins"]["sante"])


func _jouer() -> void:
	for i in 3:
		await process_frame
	_p.nouvelle_partie(7)
	await _attendre(func(): return false, 1.0)
	_n = 1
	_p.hud.fermer_panneau()
	if _p.hud.guide:
		_p.hud.guide.visible = false
	for id in ["taille_silex", "maitrise_feu", "emmanchement"]:
		root.get_node("Technologies").maitriser(id)
	_p.hud.fermer_panneau()
	# un pré loin de l'eau, près du départ
	for r in range(0, 900, 60):
		for k in 12:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(TAU * k / 12.0) * r
			if _lieu == Vector2.ZERO and range(12).all(func(j): return [60.0, 160.0, 260.0].all(func(l): return not _p.monde.eau_bloque(q + Vector2.from_angle(TAU * j / 12.0) * l))):
				_lieu = q
	_p.humain.position = _lieu
	await _attendre(func(): return false, 2.0)
	var h = _p.humain
	E.ajouter({"biface": 1, "epieu": 1, "arc": 1, "fleche": 30, "lance": 1})
	_heure(0.3)

	# 1. la bête entend le pas de course, pas les pas lents
	_pre()
	var b := _bete("biche", 60.0)
	E.equiper("epieu")
	await _attendre(func(): return false, 1.0)
	_v(not b.fuit(), "une biche à 60 pas d'un homme immobile broute tranquille")
	h.aller_vers(_lieu + Vector2(30, 0), true)
	_v(await _attendre(func(): return b.fuit(), 2.0) < 2.0, "on court vers elle : elle détale")
	_p.monde.retirer_objet(b)

	# 2. un seul toucher : approche, bond, coups, poursuite, dépeçage
	for cas in [["lapin", "biface", 70.0, 25.0], ["biche", "epieu", 105.0, 40.0], ["renne", "lance", 105.0, 40.0], ["gazelle", "arc", 130.0, 40.0]]:
		_pre()
		b = _bete(cas[0], cas[2])
		E.equiper(cas[1])
		await process_frame
		var avant: int = E.quantite("viande_crue")
		var debut: Vector2 = h.position
		_v(_p.a_portee_de_clic(b), "%s : on peut la viser de %d" % [cas[0], cas[2]])
		h.aller_agir(b)
		var lent := false
		var loin := 0.0
		var t := 0.0
		var photo := false
		while t < cas[3] and is_instance_valid(b) and not b.epuise:
			await process_frame
			t += root.get_process_delta_time()
			lent = lent or (h.allure_vue > 8.0 and h.allure_vue < h.vitesse * 0.66)
			loin = maxf(loin, debut.distance_to(b.position))
			if h.occupe() and not photo and cas[0] == "biche":
				photo = true
				await _photo("1_coup")
			if h.cible_objet == null and not h.occupe() and not b.epuise:
				h.aller_agir(b)      # le joueur insiste s'il l'a semé
		_v(b.epuise and E.quantite("viande_crue") > avant, "%s au %s : chassé et dépecé en %.1f s (+%d viande)" % [cas[0], cas[1], t, E.quantite("viande_crue") - avant])
		if cas[1] != "arc":
			_v(lent, "%s : approche à pas lents" % cas[0])
		if is_instance_valid(b):
			_p.monde.retirer_objet(b)

	# 2 bis. une bête qui l'a semé se chasse de nouveau : le souffle repart à neuf
	_pre()
	b = _bete("biche", 105.0)
	E.equiper("epieu")
	h.aller_agir(b)
	h._traque_s = 999.0
	_v(await _attendre(func(): return h.cible_objet == null, 1.0) < 1.0, "semé, il renonce")
	h.aller_agir(b)
	await _attendre(func(): return false, 0.3)
	_v(h.cible_objet == b, "on la vise de nouveau : la chasse repart")
	h.annuler()
	_p.monde.retirer_objet(b)

	# 3. la bête tombe et reste au sol ; sa dépouille survit à une sauvegarde
	_pre()
	b = _bete("biche", 45.0)
	E.equiper("lance")
	b.blessures = 3
	b.agir(h.membre_id)
	_v(b.abattue and b.visible and not b.epuise and b.est_interactif(), "abattue, elle reste au sol, à dépecer")
	await _attendre(func(): return false, 1.0)
	await _photo("2_depouille")
	_v(absf(absf(b.sprite.rotation) - PI / 2.0) < 0.01, "elle est couchée sur le flanc")
	var d: Dictionary = JSON.parse_string(JSON.stringify(b.vers_dict()))
	var b2 := _bete("biche", 0.0)
	b2.depuis_dict(d)
	_v(b2.abattue and b2.position.distance_to(b.position) < 0.1 and b2._butin == b._butin, "la dépouille est gardée par la sauvegarde")
	_p.monde.retirer_objet(b2)
	_p.monde.retirer_objet(b)

	# 4. la charge : un pas de côté l'évite, rester devant fait mal
	for ecart in [true, false]:
		_pre()
		b = _bete("sanglier", 30.0)
		b._menace = h.position
		b._charge = {"attente": 0.9, "sur": h, "riposte": b.def["chasse"]["riposte"], "reste": 0.0, "touches": []}
		var s0 := _sante()
		await _attendre(func(): return b._charge.get("reste", 0.0) > 0.0, 2.0)
		if ecart:
			h.position += Vector2(0, 30)
		else:
			await _photo("3_charge")
		await _attendre(func(): return b._charge.is_empty(), 3.0)
		if ecart:
			_v(_sante() >= s0 - 0.5, "un pas de côté évite la charge du sanglier")
		else:
			_v(_sante() < s0 - 3.0, "resté devant, on est blessé (-%.0f)" % (s0 - _sante()))
		_p.monde.retirer_objet(b)

	# 5. un loup, la nuit : lance en main, on se bat ; il peut être tué
	_heure(0.8)
	_pre()
	E.equiper("lance")
	b = _bete("loup", 90.0)
	await _attendre(func(): return b._bond > 0.0, 6.0)
	await _photo("4_loup")
	h.position += Vector2(0, 24)
	var s1 := _sante()
	await _attendre(func(): return b._reprise > 0.0, 1.5)
	_v(_sante() >= s1 - 0.5, "le loup bondit où l'on était : on l'a esquivé")
	h.position = b.position + Vector2(-20, 0)
	h.aller_agir(b)
	_v(await _attendre(func(): return b.blessures > 0, 4.0) < 4.0, "lance en main, on frappe le loup")
	_v(await _attendre(func(): return b.fuit() or b.abattue, 8.0) < 8.0, "blessé, il bat en retraite")
	b.blessures = int(b.def["chasse"]["robustesse"]) - 1
	b.position = h.position + Vector2(20, 0)
	b.agir(h.membre_id)
	_v(b.abattue, "touché encore, il tombe")
	b.agir(h.membre_id)
	_v(b.epuise, "sa dépouille se dépèce")
	# frapper ne met pas à l'abri : qui reste planté devant se fait mordre, sans en mourir
	for id in ["loup", "ours"]:
		_pre()
		b = _bete(id, 26.0)
		b.taniere = Vector2(INF, INF)
		h.aller_agir(b)
		var morsures := 0
		var s2 := _sante()
		var t2 := 0.0
		var coups := 0
		var avant2 := 0
		while t2 < 40.0 and not b.abattue and not (b.fuit() and b._furie < 0.0) and _sante() > 0.0:
			await process_frame
			t2 += root.get_process_delta_time()
			if b.blessures > avant2:
				avant2 = b.blessures
				coups += 1
			if _sante() < s2 - 2.0:
				morsures += 1
			s2 = _sante()
			if h.cible_objet == null and not h.occupe():
				h.aller_agir(b)
		_v(morsures >= 1 and _sante() > 25.0, "%s : il rend les coups (%d coups reçus, %d morsures, vie %d, %.1f s)" % [id, coups, morsures, _sante(), t2])
		_p.monde.retirer_objet(b)
	# main tenue : le prédateur qui arrive passe avant la cueillette, même en plein geste
	for arme in ["lance", ""]:
		_pre()
		if arme != "":
			E.equiper(arme)
		else:
			E.retirer({"lance": 1})
		var silex: Array = []
		for i in 12:
			silex.append(_p.monde.placer_objet("silex_sol", _lieu + Vector2.from_angle(i) * 14.0))
		b = _bete("loup", 100.0)
		var cueilli := false
		var defendu := false
		var t3 := 0.0
		while t3 < 8.0 and not defendu:
			_p.ramasser_autour()
			await process_frame
			t3 += root.get_process_delta_time()
			cueilli = cueilli or silex.any(func(x): return not is_instance_valid(x) or x.epuise)
			defendu = b.blessures > 0 or (arme == "" and b.fuit())
		_v(cueilli and defendu, "main tenue (%s) : il ramasse, puis fait face au loup" % (arme if arme != "" else "mains vides"))
		for x in silex:
			if is_instance_valid(x):
				_p.monde.retirer_objet(x)
		_p.monde.retirer_objet(b)
	# tant qu'un fauve éveillé est tout près, la main tenue ne cueille plus rien : ni pendant qu'il recule
	# après une morsure, ni quand il se tient là sans attaquer
	E.ajouter({"lance": 1})
	for cas in ["combat", "calme", "crié"]:
		_heure(0.8 if cas != "calme" else 0.05)
		_pre()
		if cas == "crié":
			E.retirer({"lance": E.quantite("lance")})
		else:
			E.equiper("lance")
		var pierres: Array = []
		for i in 16:
			pierres.append(_p.monde.placer_objet("silex_sol", _lieu + Vector2.from_angle(i) * (8.0 + i * 2.0)))
		b = _bete("ours", 30.0)
		b.taniere = Vector2(INF, INF)
		var fautes := 0
		var pres := 0.0
		var t4 := 0.0
		var reste: int = pierres.size()
		if cas == "combat":
			b._furie = E.temps_jeu + 8.0
			b._ennemi = h
			b._proie = h
			b._mordre(b.def["comportement"]["predateur"], {})      # il vient de mordre : il recule, encore tout près
		while t4 < 6.0 and not b.abattue:
			_p.ramasser_autour()
			await process_frame
			t4 += root.get_process_delta_time()
			var n: int = pierres.filter(func(x): return is_instance_valid(x) and not x.epuise).size()
			if h.position.distance_to(b.position) < 60.0:
				pres += root.get_process_delta_time()
				fautes += reste - n
			reste = n
			if h.cible_objet != null and h.cible_objet != b and h.position.distance_to(b.position) < 45.0:
				fautes += 1
		_v(pres > 0.3 and fautes == 0, "ours tout près (%s, %.1f s) : aucune cueillette (%d)" % [cas, pres, fautes])
		for x in pierres:
			if is_instance_valid(x):
				_p.monde.retirer_objet(x)
		_p.monde.retirer_objet(b)
	# toucher une bête éloignée suffit
	_heure(0.3)
	E.ajouter({"lance": 1})
	E.equiper("lance")
	_pre()
	b = _bete("renne", 220.0)
	await process_frame
	_p.toucher_monde(b.position - Vector2(0, 10))
	_v(h.cible_objet == b, "toucher un renne à 220 : il part vers lui")
	_v(await _attendre(func(): return b.blessures > 0, 30.0) < 30.0, "et il l'atteint")
	_p.monde.retirer_objet(b)
	# mains vides : on crie, comme avant
	E.retirer({"biface": 1, "epieu": 1, "arc": 1, "lance": 1})
	_pre()
	b = _bete("loup", 40.0)
	b.agir(h.membre_id)
	_v(E.quantite("lance") == 0 and b.blessures == 0 and b.fuit(), "sans arme en main, un cri le fait reculer")
	_p.monde.retirer_objet(b)

	# 6. on reprend la main à tout moment, même pendant un geste
	_heure(0.3)
	_pre()
	E.ajouter({"lance": 1})
	E.equiper("lance")
	b = _bete("biche", 100.0)
	await process_frame
	h.aller_agir(b)
	await _attendre(func(): return false, 0.5)
	Input.action_press("gauche")
	await _attendre(func(): return false, 0.2)
	Input.action_release("gauche")
	_v(h.cible_objet == null, "marcher annule la chasse")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
