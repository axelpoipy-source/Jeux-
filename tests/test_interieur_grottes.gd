extends SceneTree
## Intérieur des grottes (21/12) : chaque entrée mène à son propre réseau, toujours le même ; toutes
## les salles se rejoignent à pied depuis l'entrée, sur de nombreuses graines ; on entre avec ses
## compagnons, on ressort devant l'entrée ; il y fait noir, à l'abri des saisons ; on y peint ; la
## carte de la grotte est à part ; la sauvegarde ramène au même endroit.
## Usage : godot --headless --path . -s tests/test_interieur_grottes.gd

const GRAINES := 40
const SOL := 0
const ROCHE := 1

var _partie: Node
var _n := 0
var _ok := true
var _entree := Vector2.ZERO
var _grotte: Node
var _cle := ""
var _sauve := {}
var _vus := {}
var _paroi := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_interieur_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").evenement.connect(func(e, _d = null): _vus[e] = true)
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Chargé à l'exécution : les scripts qui parlent aux autoloads ne se compilent pas avant.
func _generateur() -> GDScript:
	return load("res://scripts/generateur_grotte.gd")


func _recette(id: String) -> Dictionary:
	for r in root.get_node("Donnees").recettes:
		if r.get("place_objet", "") == id:
			return r
	return {}


## Cases (en cases du réseau) où l'on tient debout, atteintes à pied depuis l'arrivée.
func _atteintes(g: RefCounted) -> Dictionary:
	var marche := func(c: Vector2i) -> bool:
		return g.a(c.x, c.y) == SOL and g.a(c.x, c.y - 1) != ROCHE and g.a(c.x, c.y - 2) != ROCHE
	var d := Vector2i((g.arrivee / g.case_u - Vector2(g.origine)).round())
	var vues := {d: true}
	var file := [d]
	while not file.is_empty():
		var c: Vector2i = file.pop_back()
		for v in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not vues.has(c + v) and marche.call(c + v):
				vues[c + v] = true
				file.append(c + v)
	return vues


func _pres(vues: Dictionary, p: Vector2, r: int) -> bool:
	var c := Vector2i(p.round())
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if vues.has(c + Vector2i(x, y)):
				return true
	return false


func _reseaux() -> void:
	var donnees = root.get_node("Donnees")
	var cu: float = _partie.monde.case_u
	var n: int = _partie.monde.n
	var fermees := 0
	var hors := 0
	var roles := {}
	var salles := 0
	for s in GRAINES:
		var g : RefCounted = _generateur().new(1000 + s, "3:%d" % s, Vector2i(0, 1300), "montagne", cu, n)
		var vues := _atteintes(g)
		salles += g.salles.size()
		for sa in g.salles:
			roles[sa["role"]] = true
			if not _pres(vues, sa["c"], 2):
				fermees += 1
		for c in g.culs:
			if not _pres(vues, c, 2):
				fermees += 1
		for o in g.objets:
			if not donnees.objets.has(o["id"]):
				hors += 1
			elif not _pres(vues, o["pos"] / cu - Vector2(g.origine), 3):
				hors += 1
	verifier(fermees == 0, "%d grottes, %d salles : toutes se rejoignent à pied (%d fermées)" % [GRAINES, salles, fermees])
	verifier(hors == 0, "chaque trouvaille est à portée (%d hors d'atteinte)" % hors)
	for r in donnees.grottes["roles"]:
		verifier(roles.has(r["id"]), "salle « %s » rencontrée" % r["id"])
	var a : RefCounted = _generateur().new(5, "x", Vector2i(0, 1300), "montagne", cu, n)
	var b : RefCounted = _generateur().new(5, "x", Vector2i(8, 1300), "montagne", cu, n)
	var c : RefCounted = _generateur().new(5, "y", Vector2i(0, 1300), "montagne", cu, n)
	verifier(a.cases == b.cases and a.objets.size() == b.objets.size(), "même entrée, mêmes galeries (quel que soit l'ordre des visites)")
	verifier(a.cases != c.cases, "autre entrée, autres galeries")


## Marche réelle (murs, eau et objets solides posés) : de l'arrivée, on atteint chaque salle.
func _marche(k: Node, h: Node2D) -> void:
	var g: RefCounted = k.gen.galerie(k.gen.rang_grotte(h.position))
	k.suivre((Vector2(g.origine) + Vector2(g.l, g.h) / 2.0) * k.case_u, true)
	var pas := 8.0
	var d := Vector2i((h.position / pas).round())
	var vues := {d: true}
	var file := [d]
	while not file.is_empty():
		var c: Vector2i = file.pop_back()
		for v in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not vues.has(c + v):
				var l: bool = k.libre(Vector2(c + v) * pas, 4.0, h)
				vues[c + v] = l
				if l:
					file.append(c + v)
	var ratees := 0
	for s in g.salles:
		var ok := false
		var c := Vector2i((g._monde(s["c"]) / pas).round())
		for y in range(-5, 6):
			for x in range(-5, 6):
				ok = ok or vues.get(c + Vector2i(x, y), false)
		ratees += int(not ok)
	verifier(ratees == 0, "avec les pierres en place, les %d salles restent accessibles (%d bouchées)" % [g.salles.size(), ratees])
	k.suivre(h.position, true)


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var etat = root.get_node("Etat")
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	if _n == 8:
		_partie.hud.fermer_panneau()
		_reseaux()
		etat.ajouter_membre(-1)
		h.position = k.gen.depart        # loin de la grotte du début de partie
		_entree = h.position + Vector2(0, -30)
		_grotte = k.placer_objet("grotte", _entree)
		_cle = _partie.cle_grotte(_grotte)
		verifier(_grotte.def.get("libelle_action", "") == "Entrer dans la grotte", "l'action dit d'entrer")
	if _n == 12:
		for m in _partie.humains.values():
			m.position = h.position + Vector2(10, 4) if m != h else h.position
		_grotte.agir(h.membre_id)
	if _n > 12 and _n < 399:
		if k.sous_terre(h.position) and not _partie._passe and _n > 20:
			_n = 399
		return false
	if _n == 400:
		verifier(k.sous_terre(h.position), "on est dans la grotte")
		verifier(_vus.has("grotte_exploree") and _vus.has("grotte_entree"), "évènements de l'exploration et de l'entrée")
		verifier(k.biome_a(h.position) == "grotte", "le lieu est « grotte »")
		var dedans := 0
		for m in _partie.humains.values():
			dedans += int(k.sous_terre(m.position) and k.libre(m.position, 3.0, m))
		verifier(dedans == _partie.humains.size() and dedans >= 2, "sans camp, les compagnons entrent aussi (%d)" % dedans)
		_marche(k, h)
	if _n == 405:
		verifier(k.cycle.obscurite != null, "il fait noir")
		var lp: Node2D = k._lumiere_portee
		var nu: float = lp.source()["rayon_px"]
		etat.inventaire["torche"] = 1
		etat.equiper("torche")
		verifier(float(lp.source()["rayon_px"]) > nu * 1.5, "la torche éclaire bien plus loin (%d -> %d)" % [nu, lp.source()["rayon_px"]])
		var g: RefCounted = k.gen.galerie(k.gen.rang_grotte(h.position))
		verifier(not k.libre((Vector2(g.origine) + Vector2(1, 1)) * k.case_u, 4.0, h), "la roche arrête la marche")
		verifier(str(etat.meteo("grotte").get("id", "")) == "clair", "ni pluie ni neige sous la roche")
		verifier(not _partie.camp.place_valide(_recette("feu_tribu"), h.position)["ok"], "on ne bâtit pas dans une grotte")
		verifier(k.atlas.region(k.morceau_de(h.position)) != k.atlas.region(k.morceau_de(_entree)), "la carte de la grotte est à part de celle du monde")
		verifier(k.atlas.vu_a(h.position), "la galerie se dévoile")
		# peindre la paroi lisse de l'entrée ou d'une salle
		for o in g.objets:
			if o["id"] == "paroi_lisse":
				_paroi = o["pos"]
				break
		h.position = _partie._place_libre_pres_de(_paroi + Vector2(0, 8))
		_partie._recadrer()
	if _n == 410:
		verifier(k.objet_id_proche("grotte", h.position, 40.0) != null, "la paroi lisse vaut une grotte pour peindre")
		for r in root.get_node("Donnees").recettes:
			if r["id"] == "peindre_paroi":
				_partie._terminer_recette(r)
		var paroi: Node = null
		for o in k._tous():
			if "epuise" in o and o.position == _paroi:
				paroi = o
		verifier(paroi != null and paroi.epuise and paroi.visible and paroi.sprite.animation == "peinte", "la paroi garde la peinture")
		verifier(_vus.has("paroi_peinte"), "la peinture compte pour le savoir")
		_sauve = JSON.parse_string(JSON.stringify(k.vers_dict()))
		_partie.sauvegarder()
		_paroi = h.position
		_partie.charger()
	if _n == 420:
		verifier(_partie.humain.position.distance_to(_paroi) < 40.0, "la partie reprend au même endroit, sous terre")
		verifier(k.gen.rang_ouverte(_cle) >= 0 and k.libre(_partie.humain.position, 3.0, _partie.humain), "les galeries sont là au chargement")
		var peinte := false
		for o in k._tous():
			peinte = peinte or ("epuise" in o and o.def["id"] == "paroi_lisse" and o.epuise and o.sprite.animation == "peinte")
		verifier(peinte, "la peinture aussi")
		# marcher jusqu'à la lumière fait sortir
		var g2: RefCounted = k.gen.galerie(k.gen.rang_grotte(_partie.humain.position))
		# la sortie n'est que de la lumière : pas de dessin, mais on la touche et elle se voit
		var so: Node = k.objet_id_proche("sortie_grotte", g2.sortie, 60.0)
		verifier(so != null and not so.sprite.visible and so._clarte != null and so._clarte.texture != null, "la sortie n'est que de la lumière")
		if so and so._clarte:
			var im: Image = so._clarte.texture.get_image()
			verifier(im.get_pixel(im.get_width() / 2, im.get_height() - int(so.def["clarte"]["dessous"]) - 2).a > 0.95, "plein jour au creux de la brèche")
			verifier(k.objet_sous(so.position + Vector2(0, -12)) == so, "on touche la lumière pour sortir")
			verifier(so.verifier()["ok"] and so.est_interactif(), "et l'action est possible")
		_partie.humain.position = g2.sortie - Vector2(0, 4)
	if _n > 420 and _n < 899:
		if not k.sous_terre(_partie.humain.position) and not _partie._passe:
			_n = 899
		return false
	if _n == 900:
		verifier(_partie.humain.position.distance_to(_entree) < 60.0, "on ressort devant l'entrée")
	if _n == 905:
		verifier(k.cycle.obscurite == null, "le jour revient")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
