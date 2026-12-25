extends SceneTree
## Les dangers de la cité (data/perils.json, demande d'Axel du 24/12) : la crue ne vient que d'une eau qui
## coule et la digue la retient ; l'incendie reste gérable et la chaîne de seaux l'éteint ; la maladie gagne
## la ville et se soigne ; l'hiver dur brûle le bois. Rien en mode créatif ; une ville n'en meurt jamais.
## Usage : godot --headless --path . -s tests/test_perils.gd

const PAS := 1.0 / 360.0              # une seconde de jeu

const Aide := preload("res://tests/aide_cite.gd")
var _partie: Node
var _ok := true
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_perils_test.json"
	_etat.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


func maitriser(ids: Array) -> void:
	for id in ids:
		_tech.etats[id]["etat"] = "maitrisee"


## Une ville de cette taille, à l'arrêt : seuls les dangers la changent.
func _peupler(cite: Node, habitants: int) -> void:
	_etat.cite["population"] = float(habitants)
	_etat.cite["vivres"] = habitants * 6.0
	for id in _etat.cite["stock"]:
		_etat.cite["stock"][id] = 300.0
	cite._memo.clear()


## Joue le danger jusqu'au bout, seconde par seconde ; à chaque pas, « geste » peut agir.
func _jusqu_au_bout(perils: Node, geste := Callable()) -> int:
	var s := 0
	while not perils.actif().is_empty() and s < 3000:
		if geste.is_valid():
			geste.call(s)
		perils.compter(PAS)
		s += 1
	return s


## Une rive d'un de ces types, où tiennent quelques parcelles.
func _rive(cite: Node, codes: Array, sans_courant := false) -> Rect2:
	var c: Vector2 = cite.centre()
	for anneau in range(6, 130):
		for i in 24:
			var p := c + Vector2.from_angle(TAU * i / 24.0) * anneau * 48.0
			if int(cite.carte.eau_a(p)) in codes:
				for d in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
					for recul in [90.0, 120.0]:
						var r := Rect2(p + d * recul - Vector2(120, 92), Vector2(240, 184))
						if sans_courant and _coule_pres(cite, r.get_center(), 340.0):
							continue
						if Aide.places(cite, "maisons", r, cite.obstacles(r)) >= 3:
							return r
	return Rect2()


func _batir_tout(cite: Node, recette: String) -> void:
	for l in cite.lots():
		if not cite.bati(l):
			l["r"] = "batir_champ" if l["t"] == "champs" else recette
			cite._indexer(l)
			cite._dessiner(l)
	cite._apres_changement(-1)


func _jouer() -> void:
	await images(5)
	await _partie.nouvelle_partie(20)
	await images(5)
	var cite: Node = _partie.monde.cite
	var h: Node2D = _partie.humain
	_partie.monde.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	_etat.gestion_tribu = true
	_etat.etat_tribu = 100.0
	await images(70)
	maitriser(["agriculture", "poterie", "maison_torchis", "bronze", "hutte_herbes"])
	cite._attente = 2.0
	await images(3)
	var perils: Node = cite.perils
	cite.set_process(false)               # le temps n'avance que par le test
	verifier(cite.existe() and perils.actif().is_empty(), "la cité naît sans danger")
	Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", Vector2(262, 190), [150, 900]))
	Aide.tracer(cite, "champs", Aide.site(cite, "champs", Vector2(240, 122), [150, 900]))

	_donnees(perils)
	_calendrier(cite, perils)
	await _incendie(cite, perils)
	_maladie(cite, perils)
	_hiver(cite, perils)
	await _crue(cite, perils)
	_reprise(perils)
	await _fenetre(cite, perils)
	_creatif(cite, perils)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _donnees(perils: Node) -> void:
	for p in perils.conf()["perils"]:
		verifier(FileAccess.file_exists("res://assets/" + p["icone"]), "le signe de « %s » existe" % p["nom"])
	verifier(perils.decl("crue")["eaux"].all(func(c): return int(c) in [3, 4]), "une crue ne vient que d'une rivière ou d'un fleuve")
	var tech: Dictionary = root.get_node("Donnees").technologies_par_id
	verifier(perils.decl("maladie")["protege"].all(func(x): return tech.has(x["technologie"]) if x.has("technologie") else root.get_node("Donnees").objets.has(x["objet"])), "ce qui protège de la maladie existe")


func _calendrier(cite: Node, perils: Node) -> void:
	_peupler(cite, 200)
	_batir_tout(cite, "construire_maison_torchis")
	var repit := float(perils.conf()["calendrier"]["repit_jours"])
	var jours := 0.0
	var debuts := []
	var avant := ""
	while jours < 40.0:
		perils.compter(1.0 / 60.0)
		jours += 1.0 / 60.0
		var id := str(perils.actif().get("id", ""))
		if id != "" and avant == "":
			debuts.append(jours)
		avant = id
	verifier(debuts.size() >= 4 and debuts[0] >= repit, "répit de %.1f jours, puis %d dangers en 40 jours" % [debuts[0] if not debuts.is_empty() else -1.0, debuts.size()])
	var serre := false
	for i in range(1, debuts.size()):
		serre = serre or debuts[i] - debuts[i - 1] < 2.5
	verifier(not serre, "jamais deux dangers coup sur coup")
	verifier(cite.population() > 120, "sans rien faire, 40 jours de dangers ne vident pas la ville (%d sur 200)" % cite.population())
	_etat.cite["perils"]["actif"] = {}
	perils.etat()["jour"] = 0.0
	perils.etat()["prochain"] = 9999.0


func _incendie(cite: Node, perils: Node) -> void:
	_batir_tout(cite, "construire_maison_torchis")
	var perdus := []
	var sauves := []
	_seaux(cite, perils)
	_etat.reserve["seau"] = perils.accourus()
	for essai in 12:
		for aide in [false, true]:
			_batir_tout(cite, "construire_maison_torchis")
			perils.commencer("incendie")
			var a: Dictionary = perils.actif()
			_jusqu_au_bout(perils, func(s): if aide and s == 25: perils.ordonner("chaine"))
			(sauves if aide else perdus).append(int(a["perdus"]))
	var maxi_: int = perdus.max()
	verifier(maxi_ <= 3 and maxi_ > 0, "un incendie laissé seul prend au plus 3 bâtiments (%s)" % [perdus])
	verifier(sauves.max() <= 1, "avec une chaîne de seaux au bout de 25 s, presque rien n'est perdu (%s)" % [sauves])
	# un vrai toucher sur la maison en feu
	_batir_tout(cite, "construire_maison_torchis")
	perils.commencer("incendie")
	await images(2)
	var l: Dictionary = perils._lot(int(perils.actif()["feux"][0]["k"]))
	verifier(cite._noeuds[int(l["k"])].get_children().any(func(n): return n is AnimatedSprite2D), "des flammes sortent de la maison")
	verifier(perils.toucher(cite._pos(l) - Vector2(0, 12)) and perils.actif()["chaine"], "toucher la maison en feu appelle les seaux")
	perils.actif()["feux"][0]["b"] = 0.999
	perils.compter(PAS)
	verifier(not cite.bati(l) and perils.etat()["ruines"].size() > 0, "la maison perdue laisse une ruine")
	verifier(not cite.bloque(cite._pos(l) - Vector2(0, 6), 2.0), "on passe où étaient ses murs")
	_jusqu_au_bout(perils)
	l["v"] = "construire_maison_torchis"
	cite.changee.emit()
	verifier(not perils.etat()["ruines"].any(func(x): return int(x[0]) == int(l["k"])), "la ruine s'en va quand on rebâtit")
	l["v"] = ""


## Un seau par villageois dans la réserve ; sans seau, il reste à abattre la maison, qui part avec son contenu.
func _seaux(cite: Node, perils: Node) -> void:
	_etat.reserve.erase("seau")
	perils.commencer("incendie")
	verifier(not perils.ordonner("chaine") and not perils.actif()["chaine"], "sans seau, pas de chaîne")
	var l: Dictionary = perils._lot(int(perils.actif()["feux"][0]["k"]))
	_etat.cite["vivres"] = 1000.0
	verifier(perils.ordonner("abattre") and not cite.bati(l) and perils.actif()["feux"].is_empty(), "abattre la maison arrête le feu")
	verifier(float(_etat.cite["vivres"]) < 1000.0 and float(_etat.cite["vivres"]) > 0.0, "et ce qu'elle contient est perdu (%d vivres sur 1000)" % (1000 - int(_etat.cite["vivres"])))
	_jusqu_au_bout(perils)
	_batir_tout(cite, "construire_maison_torchis")
	perils.commencer("incendie")
	var temps := []
	for n in [2, perils.accourus()]:
		_etat.reserve["seau"] = n
		perils.actif()["chaine"] = false
		verifier(perils.ordonner("chaine") and int(_etat.reserve["seau"]) == n, "les seaux sont rendus (%d)" % n)
		var f: Dictionary = perils.actif()["feux"][0]
		var e := float(f["e"])
		perils.compter(PAS)
		temps.append(float(f["e"]) - e)
	verifier(temps[1] > temps[0] * 1.5, "plus il y a de seaux, plus vite il s'éteint (%s)" % [temps])
	var gens := []
	for i in perils.accourus() + 4:
		gens.append(Node2D.new())
	var porteurs := gens.filter(func(p): return perils.donner_un_seau(p))
	verifier(porteurs.size() == perils.accourus(), "autant de porteurs que de seaux (%d)" % porteurs.size())
	perils._porteurs.clear()
	for p in gens:
		p.free()
	_jusqu_au_bout(perils)


func _maladie(cite: Node, perils: Node) -> void:
	_batir_tout(cite, "construire_maison_torchis")
	var pertes := {}
	for cas in ["rien", "gestes", "medecine"]:
		_peupler(cite, 400)
		if cas == "medecine":
			maitriser(["medecine"])
		perils.commencer("maladie")
		var pic := [0]
		var bras := [cite.actifs()]
		var vus := [0]
		_jusqu_au_bout(perils, func(s):
			pic[0] = maxi(pic[0], perils.malades())
			vus[0] = maxi(vus[0], perils.feux._malades.size())
			cite._memo.clear()
			bras[0] = mini(bras[0], cite.actifs())
			if cas == "gestes" and s == 60:
				perils.ordonner("quarantaine")
				perils.ordonner("soins"))
		pertes[cas] = 400 - cite.population()
		if cas == "rien":
			verifier(vus[0] > 0, "un signe flotte sur les maisons touchées (%d)" % vus[0])
			verifier(pic[0] > 60, "la maladie gagne la ville (%d malades sur 400)" % pic[0])
			verifier(bras[0] < 200, "les malades ne travaillent plus (%d bras sur 240)" % bras[0])
	verifier(pertes["rien"] > 8 and pertes["rien"] < 64, "sans rien faire, %d morts sur 400" % pertes["rien"])
	verifier(pertes["gestes"] * 2 < pertes["rien"], "quarantaine et soins sauvent des vies (%d morts)" % pertes["gestes"])
	verifier(pertes["medecine"] * 2 < pertes["rien"], "la médecine aussi (%d morts)" % pertes["medecine"])
	verifier(not perils.possible("maladie"), "la ville est immunisée un moment")
	_tech.etats["medecine"]["etat"] = "cachee"


func _hiver(cite: Node, perils: Node) -> void:
	_peupler(cite, 300)
	perils.etat()["limon"] = []           # rien d'une crue passée : l'hiver seul
	perils.commencer("hiver")
	perils.compter(PAS)
	verifier(perils.effet("recolte") < 0.7, "les champs donnent moins")
	perils.ordonner("rations")
	verifier(perils.effet("rations") < 0.7 and perils.effet("arrivees") == 0.0, "rationner : on mange moins, plus personne n'arrive")
	perils.ordonner("rations")
	verifier(perils.effet("rations") == 1.0, "on peut arrêter de rationner")
	_jusqu_au_bout(perils)
	verifier(cite.population() == 300 and cite.stock("bois") < 280, "avec du bois, personne ne meurt (il en reste %d)" % cite.stock("bois"))
	_peupler(cite, 300)
	_etat.cite["stock"]["bois"] = 0.0
	_etat.reserve.erase("bois")
	perils.commencer("hiver")
	_jusqu_au_bout(perils)
	verifier(cite.population() < 300 and cite.population() > 270, "sans bois, le froid tue un peu (%d sur 300)" % cite.population())


func _crue(cite: Node, perils: Node) -> void:
	_peupler(cite, 300)
	# loin de toute rivière : la crue se mesure depuis les murs, un cours d'eau voisin suffirait
	var lac := _rive(cite, [1, 2], true)
	verifier(lac.has_area(), "un rivage de lac ou de mer sans rivière")
	if lac.has_area():
		var n: int = cite.lots().size()
		Aide.tracer(cite, "maisons", lac)
		var au_lac: Array = cite.lots().slice(n)
		verifier(not au_lac.is_empty() and au_lac.all(func(l): return perils.cote(l) == INF), "au bord d'un lac ou de la mer, rien à craindre (%d maisons)" % au_lac.size())
		for l in au_lac:
			cite.retirer(l)
	var rive := _rive(cite, [3, 4])
	verifier(rive.has_area(), "une rivière coule dans le pays")
	var avant: int = cite.lots().size()
	Aide.tracer(cite, "maisons", rive)
	Aide.tracer(cite, "champs", Rect2(rive.position + Vector2(0, 184), Vector2(240, 120)))
	_batir_tout(cite, "construire_maison_torchis")
	var bord: Array = cite.lots().slice(avant)
	for i in 200:
		perils._mesurer_des_lots()
	verifier(perils.possible("crue"), "bâtir au bord de la rivière expose à la crue")
	verifier(bord.any(func(l): return perils.cote(l) < 96.0), "les maisons de la rive sont menacées")
	perils.commencer("crue")
	var a: Dictionary = perils.actif()
	verifier(perils.niveau() == 0.0 and a["menaces"].size() >= 2, "l'eau est annoncée avant de monter (%d menacés)" % a["menaces"].size())
	for i in 58:
		perils.compter(PAS)
	verifier(a["noyes"].is_empty(), "une minute pour se préparer")
	verifier(_etat.meteo()["id"] == "orage", "l'orage éclate avec l'annonce de la crue")
	for i in 90:
		perils.compter(PAS)
	verifier(a["noyes"].size() >= 1 and perils.niveau() == 1.0, "puis l'eau entre dans %d bâtiments" % a["noyes"].size())
	verifier(cite.lots().filter(func(l): return perils.noye(int(l["k"]))).all(func(l): return perils.cote(l) < float(perils.decl("crue")["etendue_u"][1]) + 12.0), "seulement ceux du bord")
	for i in 240:                         # l'image de l'eau se calcule par petites parts
		await process_frame
		if perils.crue.visible:
			break
	verifier(perils.crue.visible, "l'eau se voit")
	var noyee: Dictionary = perils._lot(int(a["noyes"][0]))
	for i in 200:
		if perils.crue.hauteur(cite._pos(noyee)) > 15.0:
			break
		await process_frame
	verifier(perils.crue.hauteur(cite._pos(noyee)) > 15.0, "l'eau monte à mi-mur (%.0f)" % perils.crue.hauteur(cite._pos(noyee)))
	var passant = load("res://scripts/passant.gd").new()
	cite.carte.objets.add_child(passant)
	passant.configurer(cite, 3)
	passant.position = cite._pos(noyee) + Vector2(0, 6)
	for i in 400:
		passant._process(0.05)
		if perils.crue.recul(passant.position) > 20.0:
			break
	verifier(perils.crue.recul(passant.position) > 20.0, "un habitant surpris par l'eau court se mettre au sec")
	passant.free()
	var champs_noyes: Array = a["noyes"].filter(func(k): return perils._lot(int(k))["t"] == "champs")
	_jusqu_au_bout(perils)
	verifier(_etat._ciel_de_crue().is_empty(), "le ciel reprend son cours ensuite")
	verifier(int(a["emporte"]) <= 3, "elle emporte au plus 3 maisons (%d)" % int(a["emporte"]))
	if not champs_noyes.is_empty():
		verifier(perils.effet("recolte") > 1.0, "le limon rend les champs plus fertiles")
	# la digue : payée, montée, gardée pour les crues suivantes
	_batir_tout(cite, "construire_maison_torchis")
	perils.commencer("crue")
	a = perils.actif()
	var argile: int = cite.stock("argile")
	verifier(perils.ordonner("digue") and cite.stock("argile") < argile, "la digue se paie en argile et en pierre")
	_jusqu_au_bout(perils)
	verifier(a["noyes"].is_empty(), "élevée à temps, elle retient toute l'eau")
	verifier(not perils.possible("crue"), "et elle protège encore après")
	var copie = JSON.parse_string(JSON.stringify(_etat.cite))
	verifier(copie["perils"]["digue"]["tient"].size() == perils.etat()["digue"]["tient"].size(), "elle est sauvegardée avec la partie")
	_etat.cite = copie
	verifier(perils.tenu(int(a["menaces"][0])), "et tient encore après rechargement")


func _coule_pres(cite: Node, p: Vector2, r: float) -> bool:
	var n := ceili(r / 16.0)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var d := Vector2(i, j) * 16.0
			if d.length() < r and int(cite.carte.eau_a(p + d)) in [3, 4]:
				return true
	return false


## Au retour dans une partie, les distances à l'eau ne sont plus connues : la crue doit rester possible, et le
## prix de la digue ne pas bouger pendant qu'on les mesure (défauts vus par le testeur le 24/12).
func _reprise(perils: Node) -> void:
	perils.etat()["digue"] = {}
	perils._cotes.clear()
	perils.etat()["actif"] = {}
	perils.etat()["prochain"] = 0.0
	perils.compter(PAS)
	verifier(perils.actif().is_empty() and not perils._cotes.is_empty(), "au retour, aucun danger n'est tiré avant d'avoir mesuré la rive")
	for i in 60:
		if perils.actif().is_empty():
			perils.compter(PAS)
	verifier(not perils.actif().is_empty(), "il l'est juste après")
	perils.etat()["actif"] = {}
	verifier(perils.possible("crue"), "la crue reste possible après le retour")
	perils.commencer("crue")
	var prix: Dictionary = perils.cout_digue()
	perils._cotes.clear()                 # on quitte et on revient pendant la crue
	verifier(perils.cout_digue() == prix, "le prix de la digue ne change pas au retour (%s)" % prix)
	# une crue écrite à la main dans une sauvegarde d'essai se complète seule
	perils.etat()["actif"] = {"id": "crue", "k": 6, "t": 0.0}
	perils.compter(PAS)
	verifier(perils.actif().has("noyes") and perils.ordonner("digue"), "une crue incomplète se complète, et la digue s'élève")
	perils.etat()["digue"] = {}
	perils.etat()["actif"] = {}
	perils.etat()["prochain"] = 9999.0


func _fenetre(cite: Node, perils: Node) -> void:
	var hud: Node = _partie.hud
	if is_instance_valid(hud._bandeau_age):
		hud._bandeau_age.free()
	for id in ["incendie", "maladie", "hiver", "crue"]:
		hud.fermer_panneau()
		_peupler(cite, 300)
		_batir_tout(cite, "construire_maison_torchis")
		perils.etat()["digue"] = {}
		perils.commencer(id)
		await images(3)
		hud.basculer("perils")
		await images(3)
		verifier(hud._panneau_nom == "perils" and hud._panneau != null and is_instance_valid(hud._croix), "la fenêtre « %s » s'ouvre, avec sa croix" % perils.nom())
	hud.fermer_panneau()
	perils.etat()["actif"] = {}


func _creatif(cite: Node, perils: Node) -> void:
	_etat.creatif = true
	perils.etat()["prochain"] = 0.0
	perils.commencer("incendie")
	perils.compter(1.0)
	perils.compter(1.0)
	verifier(perils.actif().is_empty(), "aucun danger en mode créatif")
	_etat.creatif = false
