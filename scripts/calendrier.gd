class_name Calendrier
extends Control
## Le petit calendrier à côté du cadran des saisons (demande d'Axel, 23/12 : « un compteur de jour,
## mois, année… un calendrier qui défile »). Une plaque à la matière de l'âge, percée de trois
## fenêtres ; à l'aube, le rouleau du jour tourne, et avec lui celui du mois ou de l'année quand ils
## changent. Tout se déduit du temps de jeu (Etat.date), rien n'est gardé.
## Réglages : data/saisons.json « calendrier » ; dessins : outils/assets_cadran.py.

const CASES := ["jour", "mois", "annee"]

var grand := false:             # au doigt, la grande forme
	set(v):
		if v != grand:
			grand = v
			_poser()
var _fenetres: Dictionary = {}  # case -> Control qui coupe ce qui dépasse du rouleau
var _dessine: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	for c in CASES:
		var f := Control.new()
		f.clip_contents = true
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.draw.connect(_dessiner_rouleau.bind(c, f))
		add_child(f)
		_fenetres[c] = f
	_poser()


static func _conf() -> Dictionary:
	return Donnees.saisons.get("calendrier", {})


func _forme() -> Dictionary:
	return _conf().get("formes", {}).get("grande" if grand else "petite", {})


func _poser() -> void:
	var forme := _forme()
	if forme.is_empty():
		return
	custom_minimum_size = Vector2(forme["taille"][0], forme["taille"][1])
	size = custom_minimum_size
	for c in CASES:
		var r: Array = forme[c]
		_fenetres[c].position = Vector2(r[0], r[1])
		_fenetres[c].size = Vector2(r[2], r[3])
	_dessine = []
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	# ne se redessine que si la date, le rouleau ou l'habillage ont bougé
	var etat := [Etat.date(), _tour(), Donnees.texture(str(_forme().get("image", "")))]
	if etat != _dessine:
		_dessine = etat
		queue_redraw()
		for c in CASES:
			_fenetres[c].queue_redraw()


func _draw() -> void:
	var t := Donnees.texture(str(_forme().get("image", "")))
	if t:
		draw_texture(t, Vector2.ZERO)


## Où en est le tour de rouleau commencé à l'aube : 0 (la veille) à 1 (en place).
static func _tour() -> float:
	var d := float(_conf().get("defile_s", 0.0))
	var jour := float(Donnees.population["tribu"]["duree_jour_s"])
	if d <= 0.0 or Etat.temps_jeu < jour:       # au premier jour, rien n'a encore tourné
		return 1.0
	return smoothstep(0.0, 1.0, fposmod(Etat.temps_jeu, jour) / d)


static func mot(c: String, date: Dictionary) -> String:
	match c:
		"mois":
			return str(_conf()["mois"][date["mois"]]["court"])
		"annee":
			return str(_conf()["annee"]) % date["annee"]
	return str(date["jour"])


func _dessiner_rouleau(c: String, f: Control) -> void:
	var date: Dictionary = Etat.date()
	if date.is_empty():
		return
	var ici := mot(c, date)
	var tour := _tour()
	var avant := ici
	if tour < 1.0:
		avant = mot(c, Etat.date(Etat.temps_ciel() - float(Donnees.population["tribu"]["duree_jour_s"])))
	if avant == ici:
		_ecrire(f, ici, 0.0)
		return
	_ecrire(f, avant, -tour * f.size.y)
	_ecrire(f, ici, (1.0 - tour) * f.size.y)


## Un mot centré dans sa fenêtre, descendu de dy ; écrit au pixel d'écran, comme les chiffres des jauges.
func _ecrire(f: Control, texte: String, dy: float) -> void:
	var fin := float(Donnees.ECHELLE_ART)
	var corps := int(_forme().get("police", 13))
	var police := get_theme_default_font()
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var p := Vector2(roundf((f.size.x * fin - l) / 2.0), roundf((f.size.y / 2.0 + dy) * fin + corps * 0.36))
	f.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / fin)
	f.draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Donnees.couleur(str(_conf().get("encre", "brun_1"))))


## Ce que dit le calendrier touché ou survolé : la date en toutes lettres et la durée d'un mois.
static func bulle() -> String:
	var date: Dictionary = Etat.date()
	if date.is_empty():
		return ""
	var conf := _conf()
	var par_mois: int = Donnees.saisons["saisons"].size() * int(Donnees.saisons["duree_jours"]) / conf["mois"].size()
	return str(conf["bulle"]) % [date["jour"], conf["mois"][date["mois"]]["nom"], date["annee"]] \
		+ "\n" + str(conf["bulle_mois"]) % par_mois
