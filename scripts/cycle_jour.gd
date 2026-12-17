extends Node2D
## Cycle du jour et de la nuit : teinte ambiante (CanvasModulate), étoiles, lucioles près de
## l'eau. Tout le réglage vient de data/ambiance/ ; l'heure vient d'Etat (temps de jeu).

var monde: Node
var _modulation: CanvasModulate
var _etoiles: Sprite2D
var _cycle: Array = []
var _lucioles: Dictionary = {}
var _etait_nuit := false
var _ambiance: Dictionary = {}


func configurer(m: Node, ambiance: Dictionary, modulation: CanvasModulate, etoiles: Sprite2D) -> void:
	monde = m
	_ambiance = ambiance
	_cycle = ambiance.get("cycle", [])
	_lucioles = ambiance.get("lucioles", {})
	_modulation = modulation
	_etoiles = etoiles
	z_index = 6
	_appliquer()


## État du ciel à une heure donnée (0..1) : {teinte: Color, etoiles: float}.
func ciel_a(h: float) -> Dictionary:
	if _cycle.is_empty():
		return {"teinte": Color.WHITE, "etoiles": 0.0}
	for i in range(_cycle.size() - 1):
		var a: Dictionary = _cycle[i]
		var b: Dictionary = _cycle[i + 1]
		if h >= float(a["heure"]) and h <= float(b["heure"]):
			var t: float = (h - float(a["heure"])) / max(0.0001, float(b["heure"]) - float(a["heure"]))
			return {
				"teinte": Color.html("#" + a["teinte"]).lerp(Color.html("#" + b["teinte"]), t),
				"etoiles": lerp(float(a["etoiles"]), float(b["etoiles"]), t),
			}
	return {"teinte": Color.html("#" + _cycle[-1]["teinte"]), "etoiles": float(_cycle[-1]["etoiles"])}


func _process(_delta: float) -> void:
	_appliquer()
	queue_redraw()


func _appliquer() -> void:
	var c := ciel_a(Etat.heure())
	if _modulation:
		_modulation.color = c["teinte"]
	if _etoiles:
		_etoiles.modulate.a = c["etoiles"]
	var nuit := Etat.est_nuit()
	if nuit != _etait_nuit:
		_etait_nuit = nuit
		var msg: Dictionary = _ambiance.get("messages", {})
		if Etat.en_cours and Etat.temps_jeu > 1.0:
			Etat.dire(msg.get("crepuscule" if nuit else "aube", ""))
		Etat.signaler("nuit_tombee" if nuit else "aube_levee")


## Lucioles : quelques points qui clignotent au-dessus de l'eau, seulement la nuit.
func _draw() -> void:
	if _lucioles.is_empty() or monde == null:
		return
	var force: float = ciel_a(Etat.heure())["etoiles"]
	if force < float(_lucioles.get("seuil_nuit", 0.5)):
		return
	var couleurs: Array = _lucioles.get("couleurs", ["vegetation_4"])
	var t: float = Etat.temps_jeu
	var r := float(_lucioles.get("rayon_px", 60))
	var hmin := float(_lucioles["hauteur_px"][0])
	var hmax := float(_lucioles["hauteur_px"][1])
	for o in monde.tous_les_objets():
		if not is_instance_valid(o) or o.def.get("id", "") != "point_eau":
			continue
		for k in int(_lucioles.get("par_point_eau", 6)):
			var g := hash([monde.desc["graine"], int(o.position.x), k])
			var phase := float(g % 1000) / 1000.0 * TAU
			var x: float = o.position.x + sin(t * 0.4 + phase) * r * (0.4 + 0.6 * float(g % 7) / 7.0)
			var y: float = monde.hauteur_sol(x) - lerp(hmin, hmax, 0.5 + 0.5 * sin(t * 0.7 + phase * 2.0))
			if sin(t * 3.0 + phase * 3.0) > -0.2:
				draw_rect(Rect2(round(x), round(y), 1, 1), Donnees.couleur(couleurs[k % couleurs.size()]))
