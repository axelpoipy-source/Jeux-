extends SceneTree
## Prédateurs de la carte vue de dessus, réactivés en douceur (Axel, 18/12) : rares, jamais près du
## départ, bonnes espèces par biome ; le jour ils s'écartent, la nuit ils chassent, grognent puis
## mordent une fois et s'éloignent ; le feu et la torche équipée protègent ; crier les fait fuir.
## Usage : godot --headless --path . -s tests/test_predateurs_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t := 0
var _loup: Node = null
var _sante0 := 0.0
var _d0 := 0.0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _sante() -> float:
	var etat = root.get_node("Etat")
	return float(etat.membre(_partie.humain.membre_id)["besoins"]["sante"])


## Un loup posé à d unités du meneur (à l'est), avec l'heure voulue.
func _nouveau_loup(d: float, heure: float) -> void:
	var etat = root.get_node("Etat")
	if _loup and is_instance_valid(_loup):
		_partie.monde.retirer_objet(_loup)
	var duree: float = float(root.get_node("Donnees").population["tribu"]["duree_jour_s"])
	etat.temps_jeu = floor(etat.temps_jeu / duree) * duree + heure * duree
	var p: Vector2 = _partie.humain.position + Vector2(d, 0)
	_loup = _partie.monde.placer_objet("loup", p)
	_sante0 = _sante()
	_d0 = d
	_t = _n


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 4000:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var gen = _partie.monde.gen
		var conf: Dictionary = donnees.carte["predateurs"]
		verifier(conf.get("actif", false), "prédateurs réactivés sur la carte")
		# rareté et biomes, sur 21 x 21 morceaux (environ 500 m de côté)
		var n_pred := 0
		var trop_pres := 0
		var mauvais := []
		var permis := {"lion_cavernes": ["plaine", "collines", "toundra"], "loup": ["plaine", "collines", "foret", "toundra", "montagne"],
			"ours": ["foret", "montagne"], "hyene": ["desert", "savane"]}
		for my in range(-10, 11):
			for mx in range(-10, 11):
				for o in gen.morceau(mx, my)["objets"]:
					if not donnees.objets.get(o["id"], {}).get("comportement", {}).has("predateur"):
						continue
					n_pred += 1
					if o["pos"].distance_to(gen.depart) < float(conf["distance_depart_min_px"]):
						trop_pres += 1
					if not (o.get("biome", "") in permis.get(o["id"], [])):
						mauvais.append("%s/%s" % [o["id"], o.get("biome", "")])
		print("%d prédateurs sur 441 morceaux" % n_pred)
		verifier(n_pred >= 3 and n_pred <= 441 / 6, "prédateurs rares mais présents (%d)" % n_pred)
		verifier(trop_pres == 0, "aucun prédateur près du départ")
		verifier(mauvais.is_empty(), "chaque espèce dans ses biomes %s" % str(mauvais))
		# le jour : un loup tout près s'écarte sans mordre
		_nouveau_loup(40.0, 0.3)
		_etape = 1
	if _etape == 1 and _n - _t == 120:
		verifier(_sante() >= _sante0, "le jour, le loup ne mord pas")
		verifier(_loup.position.distance_to(_partie.humain.position) > _d0 + 5.0, "le jour, le loup s'écarte de l'homme")
		# la nuit : il repère l'homme, grogne, charge et mord une fois, puis s'éloigne
		_nouveau_loup(80.0, 0.8)
		_etape = 2
	if _etape == 2 and _n - _t == 30:
		verifier(_loup._proie != null and _loup._guet > 0.0, "la nuit, le loup repère l'homme et grogne d'abord")
		verifier(_sante() >= _sante0, "pas de morsure pendant le grognement")
	if _etape == 2 and _n - _t == 700:
		var perte: float = _sante0 - _sante()
		var pr: Dictionary = donnees.objets["loup"]["comportement"]["predateur"]
		var une: float = float(pr["degats"]) * float(donnees.carte["predateurs"]["facteur_degats"])
		verifier(perte > 0.0, "la nuit, le loup mord l'homme sans protection (-%.0f)" % perte)
		verifier(perte <= une + 0.01, "une seule morsure, puis il s'éloigne")
		# près du feu : rien
		var feu = _partie.monde.placer_objet("feu_camp", _partie.humain.position + Vector2(0, 12))
		_nouveau_loup(80.0, 0.8)
		_loup.set_meta("feu", feu)
		_etape = 3
	if _etape == 3 and _n - _t == 300:
		verifier(_sante() >= _sante0, "près du feu, aucune morsure")
		verifier(_loup.position.distance_to(_partie.humain.position) > 60.0, "le loup reste loin du feu")
		_partie.monde.retirer_objet(_loup.get_meta("feu"))
		# torche équipée : protégé aussi
		etat.ajouter({"torche": 1})
		etat.equiper("torche")
		_nouveau_loup(80.0, 0.8)
		_etape = 4
	if _etape == 4 and _n - _t == 300:
		verifier(etat.est_equipe("torche"), "torche équipée")
		verifier(_sante() >= _sante0, "torche en main, aucune morsure")
		etat.retirer({"torche": 1})
		# crier le fait fuir
		_nouveau_loup(80.0, 0.8)
		_etape = 5
	if _etape == 5 and _n - _t == 20:
		_loup.agir(_partie.humain.membre_id)
		_d0 = _loup.position.distance_to(_partie.humain.position)
		_sante0 = _sante()
	if _etape == 5 and _n - _t == 200:
		verifier(_loup._recul > 0.0, "crier fait reculer le loup")
		verifier(_loup.position.distance_to(_partie.humain.position) > _d0 + 20.0, "le loup détale")
		verifier(_sante() >= _sante0, "aucune morsure pendant sa fuite")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
