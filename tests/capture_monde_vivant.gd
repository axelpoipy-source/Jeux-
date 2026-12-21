extends SceneTree
## Captures du monde vivant pour la validation visuelle : un même établissement voisin vu à trois
## moments (campement de la préhistoire, village de l'âge du bronze, ville antique), puis une route
## pavée avec un convoi de marchands.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_monde_vivant.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _etape := 0
var _attente := 0
var _site: Dictionary = {}
var _t_fin := 0.0
const MOMENTS := [["campement", "hutte_herbes"], ["village", "commerce_etain"], ["ville", "imprimerie"]]


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_vivant.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom))
	print("capture ", nom)


## Temps de jeu juste après le palier du savoir id chez le voisin suivi (tous ses délais passés).
func _moment(mv, id: String) -> float:
	return float(mv.maitrises[id]) + 4.0 * mv.jour_s()


func _aller(mv, p: Vector2) -> void:
	var k = _partie.monde
	_partie.humain.position = p + Vector2(900, 0)
	k.suivre(_partie.humain.position, true)
	mv.maj()
	_partie.humain.position = p
	k.suivre(p, true)
	_partie._cadrer()


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 20000:
		quit(1)
		return true
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(int(_args[1]) if _args.size() > 1 else 7)
		return false
	if _n < 10 or _partie.monde == null or _partie.humain == null:
		return false
	var k = _partie.monde
	var mv = k.vivant
	if _n < _attente:
		return false
	if _n % 100 == 0:
		print("étape ", _etape, " image ", _n)
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			k.placer_objet("feu_tribu", _partie.humain.position + Vector2(30, 0))
			etat.signaler("feu_tribu_allume")
			mv._eveiller(etat.temps_jeu)
			# l'histoire du joueur : un savoir tous les trois quarts de journée
			var t: float = mv.eveil
			var techs = root.get_node("Technologies")
			var chrono: Array = root.get_node("Donnees").technologies.duplicate()
			chrono.sort_custom(func(a, b): return float(a.get("il_y_a_ans", 0)) > float(b.get("il_y_a_ans", 0)))
			for tch in chrono:
				t += mv.jour_s() * 0.75
				techs.etats[tch["id"]]["etat"] = "maitrisee"
				mv.maitrises[tch["id"]] = t
			_t_fin = t
			# le premier voisin né, celui qui aura tout connu
			var meilleur := {}
			for tt in mv._territoires_autour(Vector2.ZERO, 6000.0):
				var s: Dictionary = mv.site(tt)
				if s.is_empty() or float(s["importance"]) < 0.75:
					continue
				if meilleur.is_empty() or float(s["u"]) < float(meilleur["u"]):
					meilleur = s
			_site = meilleur
			_etape = 1
		1, 2, 3:
			var m: Array = MOMENTS[_etape - 1]
			etat.temps_jeu = maxf(_moment(mv, m[1]), float(mv.etat_site(_site, etat.temps_jeu)["depuis"]) + mv.jour_s())
			_aller(mv, _site["centre"] + Vector2(0, 70))
			_etape += 10
			_attente = _n + 260
		11, 12, 13:
			var m: Array = MOMENTS[_etape - 11]
			_capture("monde_vivant_%d_%s.png" % [_etape - 10, m[0]])
			_etape = _etape - 9
			if _etape == 4:
				_etape = 4
		4:
			# une route pavée et son convoi de marchands
			etat.temps_jeu = _t_fin + mv.jour_s() * 6.0
			var hp: Vector2 = _site["centre"]
			for r in mv.routes(hp, etat.temps_jeu):
				if r["marchands"] > 0:
					var ch: PackedVector2Array = r["points"][0]
					var p := ch[ch.size() / 3]
					_aller(mv, p + Vector2(0, 600))
					mv._convois.clear()
					mv.maj()
					if not mv._convois.is_empty():
						var grp: Array = mv._convois.values()[0]
						_aller(mv, grp[0].position + Vector2(20, 10))
						break
			_etape = 5
			_attente = _n + 240
		5:
			_capture("monde_vivant_4_route.png")
			quit(0)
			return true
	return false
