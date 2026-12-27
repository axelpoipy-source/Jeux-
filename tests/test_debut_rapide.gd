extends SceneTree
## Début de partie rapide (demande d'Axel, 18/12 : « au bout de 10 minutes max, on a déjà un
## campement »). Vérifie, sur plusieurs graines :
##  - autour du départ, de quoi faire les premiers gestes (data/carte/generation.json « depart »
##    « autour ») : silex, galets, branches, souche à amadou, feuilles, sur la terre ferme et
##    rejoignables à pied ; le premier inconnu aussi est rejoignable ;
##  - les recettes pressenties (« decouverte ») s'inscrivent seules quand on a ce qu'il faut ;
##  - un joueur qui connaît le chemin allume le feu de la tribu bien avant 10 minutes de jeu.
## Usage : godot --headless --path . -s tests/test_debut_rapide.gd [-- graine...]

const LIMITE_S := 600.0     # le campement doit être possible en moins de 10 minutes
const BUT_JOUEUR_S := 300.0 # un joueur qui sait quoi faire y arrive en 5 minutes au plus

var p: Node
var E: Node
var T: Node
var D: Node
var graines: Array = [2, 7, 11]
var gi := 0
var n := 0
var t := 0.0
var _ok := true
var cible: Node = null
var noire := {}
var _pos := Vector2.ZERO
var _immobile := 0.0
var _explore := 0.0
var _detour := 0.0
var _pos_fenetre := Vector2.ZERO
var _essais := 0
var _horloge := 0                   # Time.get_ticks_usec() de l'image précédente
const PAS_MAX_S := 0.1              # pas de jeu le plus long qu'on laisse passer en une image
const VITESSE := 4.0                # accélération voulue quand la machine suit


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		graines = []
		for a in args:
			graines.append(int(a))
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _etat(id: String) -> int:
	return ["cachee", "eclairee", "en_apprentissage", "maitrisee"].find(str(T.etat(id)))


func _rejoignable(a: Vector2, b: Vector2) -> bool:
	var k: Node = p.monde
	var m := maxi(1, ceili(a.distance_to(b) / 6.0))
	for i in m + 1:
		var q := a.lerp(b, float(i) / float(m))
		if k.eau_bloque(q) and not k.sur_pont(q):
			return false
	return true


func _verifier_depart() -> void:
	var dep: Vector2 = p.humain.position
	var vus := {}
	for o in p.monde.places:
		var id: String = o.def["id"]
		if id.begins_with("galets"):
			id = "galets"
		vus[id] = int(vus.get(id, 0)) + 1
		if not _rejoignable(dep, o.position) or p.monde.eau_a(o.position) != 0:
			verifier(false, "%s posé à %s : terre ferme, rejoignable à pied" % [id, o.position])
	print("autour du départ : ", vus)
	var g: int = E.graine
	verifier(int(vus.get("silex_sol", 0)) >= 4, "graine %d : des silex à portée" % g)
	verifier(int(vus.get("pyrite_sol", 0)) >= 1, "graine %d : de la pyrite à portée" % g)
	verifier(int(vus.get("galets", 0)) >= 2, "graine %d : des galets à portée" % g)
	verifier(int(vus.get("souche_amadouvier", 0)) >= 1, "graine %d : une souche à amadou à portée" % g)
	verifier(int(vus.get("feuilles_mortes", 0)) >= 1, "graine %d : des feuilles sèches à portée" % g)
	verifier(int(vus.get("branches_sol", 0)) >= 1, "graine %d : des branches à portée" % g)
	verifier(int(vus.get("etranger", 0)) == 1, "graine %d : un premier inconnu rejoignable" % g)


func _ressource_de(o: Node, res: String) -> bool:
	if o.epuise:
		return o.restes > 0 and o.def.get("epuisement", {}).get("restes", {}).get("ressource", {}).has(res)
	return o.def.get("ressource", {}).has(res)


## Va au plus proche objet qui donne res (ce que verrait un joueur attentif).
func _chercher(res: String) -> void:
	var h: Node = p.humain
	if cible and is_instance_valid(cible) and cible.visible and cible.est_interactif() and _ressource_de(cible, res):
		if h.cible_objet != cible:
			h.aller_agir(cible)
		return
	var best: Node = null
	var bd := INF
	for o in p.monde._tous():
		if not is_instance_valid(o) or not ("def" in o) or not o.visible or o.def.has("minage"):
			continue
		if not o.est_interactif() or not _ressource_de(o, res) or noire.has(o.get_instance_id()):
			continue
		if o.def.get("action", "") == "abattre" and not E.possede({"biface": 1}):
			continue
		var d: float = o.position.distance_to(h.position)
		if d < bd:
			bd = d
			best = o
	cible = best
	if best:
		h.aller_agir(best)
	else:
		_explore += 1.0
		h.aller_vers(h.position + Vector2(cos(_explore * 2.1), sin(_explore * 2.1)) * 200.0)


## Fabrique par le livre : la recette doit être connue (pressentie ou trouvée).
func _fabriquer(id: String) -> bool:
	for r in D.recettes:
		if r["id"] == id:
			if not E.recette_connue(id) or not p.verifier_recette(r)["ok"]:
				return false
			E.retirer(r.get("cout", {}))
			p._terminer_recette(r)
			return true
	return false


func _besoin(res: String, q: int) -> bool:
	if E.quantite(res) >= q:
		return false
	_chercher(res)
	return true


## Un pas du joueur qui connaît le chemin : silex → taille → biface → kit, allume-feu → feu →
## maîtrise du feu → rencontre → feu de la tribu. Ne combine jamais à l'aveugle : il n'utilise que
## les recettes inscrites au livre.
func _jouer() -> void:
	var h: Node = p.humain
	var ts := _etat("taille_silex")
	if ts <= 1:
		# le premier silex ramassé rapporte le point de savoir qui achète la taille
		if not _besoin("silex", 3) and ts == 1 and not T.peut_apprendre("taille_silex")["ok"]:
			_chercher("silex")
		elif ts == 1:
			T.commencer("taille_silex")
		return
	if not E.evenements_vus.has("eclat_taille"):
		if not _fabriquer("tailler_eclat"):
			_chercher("silex")
		return
	if not E.possede({"biface": 1}):
		if not _besoin("pierre", 1) and not _besoin("silex", 2):
			_fabriquer("tailler_biface")
		return
	var mf := _etat("maitrise_feu")
	if not E.evenements_vus.has("feu_allume"):
		if not E.possede({"kit_allumage": 1}):
			if not _besoin("amadou", 1) and not _besoin("silex", 1) and not _besoin("pyrite", 1):
				_fabriquer("monter_kit_allumage")
			return
		if not E.possede({"allume_feu": 1}):
			if not _besoin("amadou", 1) and not _besoin("feuilles", 2):
				_fabriquer("preparer_allume_feu")
			return
		if not _besoin("bois", 3):
			_fabriquer("allumer_feu")
		return
	if mf <= 1:
		if T.peut_apprendre("maitrise_feu")["ok"]:
			T.commencer("maitrise_feu")
		else:
			_chercher("bois")   # un point de plus viendra d'une découverte en chemin
		return
	if E.membres.size() < 2:
		var et: Node = null
		for o in p.monde._tous():
			if is_instance_valid(o) and "def" in o and o.def.get("recrue", false) and o.visible and o.est_interactif():
				if et == null or o.position.distance_to(h.position) < et.position.distance_to(h.position):
					et = o
		if et:
			h.aller_agir(et)
		else:
			_chercher("__personne")
		return
	if not _besoin("pierre", 4) and not _besoin("bois", 6):
		_fabriquer("allumer_feu_tribu")


## Le temps mesuré est du temps de JEU (delta), jamais du temps réel. Mais une image lente
## (import tout juste fini, shaders compilés, machine chargée) multipliée par l'accélération
## ferait un pas de plusieurs secondes : le héros sauterait par-dessus son but et le détecteur
## d'immobilité se déclencherait à tort. On ralentit donc l'accélération quand une image traîne,
## pour que chaque pas de jeu reste sous PAS_MAX_S, quelle que soit la charge de la machine.
func _regler_vitesse() -> void:
	var maintenant := Time.get_ticks_usec()
	if _horloge > 0 and n > 10:
		var reel := maxf(0.000001, float(maintenant - _horloge) / 1000000.0)
		Engine.time_scale = clampf(PAS_MAX_S / reel, 0.05, VITESSE)
	_horloge = maintenant


func _process(delta: float) -> bool:
	n += 1
	if n == 3:
		p.nouvelle_partie(graines[gi])
		return false
	if n < 10:
		return false
	if n == 10:
		p.hud.fermer_panneau()
		_verifier_depart()
		# rien n'est su au départ : les recettes viendront d'elles-mêmes
		verifier(not E.recette_connue("tailler_eclat"), "aucune recette connue au départ")
		Engine.time_scale = VITESSE
	_regler_vitesse()
	if paused:
		p.hud.fermer_panneau()
		paused = false
		return false
	t += delta
	for m in E.membres:
		for b in D.besoins:
			m["besoins"][b["id"]] = 100.0
	var fini := p.feu_tribu() != null
	if fini or t > LIMITE_S:
		var g: int = E.graine
		print("graine %d : feu de la tribu en %.0f s de jeu" % [g, t])
		verifier(fini, "graine %d : campement avant 10 minutes" % g)
		verifier(t <= BUT_JOUEUR_S, "graine %d : un joueur qui sait quoi faire s'installe en 5 minutes au plus" % g)
		for id in ["tailler_eclat", "tailler_biface", "monter_kit_allumage", "preparer_allume_feu", "allumer_feu", "allumer_feu_tribu", "etendre_lit_feuilles"]:
			verifier(E.recette_connue(id), "graine %d : recette pressentie sans combiner à l'aveugle : %s" % [g, id])
		Engine.time_scale = 1.0
		gi += 1
		if gi >= graines.size():
			E.effacer_sauvegarde()
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
		n = 2
		t = 0.0
		cible = null
		noire.clear()
		return false
	var h: Node = p.humain
	if h.occupe():
		_immobile = 0.0
		_pos_fenetre = h.position
		return false
	# pas de recherche de chemin : comme un joueur, on contourne ce qui barre la route (eau,
	# rocher) par un détour, et on renonce à un objet qu'on n'atteint toujours pas
	if _detour > 0.0:
		_detour -= minf(delta, PAS_MAX_S)
		if h.position.distance_to(_pos) > 1.0:
			_pos = h.position
			return false
	# une image lente ne compte pas pour plusieurs secondes d'immobilité
	_immobile += minf(delta, PAS_MAX_S)
	if _immobile > 3.0:
		var bouge: bool = h.position.distance_to(_pos_fenetre) > 12.0
		_pos_fenetre = h.position
		_immobile = 0.0
		if not bouge:
			_essais += 1
			if cible and is_instance_valid(cible) and _essais >= 3:
				noire[cible.get_instance_id()] = true
				cible = null
				_essais = 0
			h.annuler()
			var a := float(_essais) * 2.4 + _explore
			h.aller_vers(h.position + Vector2(cos(a), sin(a)) * 140.0)
			_detour = 3.0
			_pos = h.position
			return false
	_pos = h.position
	_jouer()
	return false
