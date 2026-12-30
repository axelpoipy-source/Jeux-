extends "res://scripts/objet_carte.gd"
## Une bête apprivoisée ou née à l'enclos (règles : scripts/elevage.gd). Elle suit celui qui la mène, sinon elle va
## et vient dans son enclos ou reste près d'où on l'a laissée. La première génération garde l'allure de son
## ancêtre sauvage ; ses petits, eux, sont chèvres, cochons ou vaches, chacun sa robe.

## n : numéro ; suit : membre qu'elle suit (-1 : personne) ; ne : née à l'enclos ; petit, age (jours) ; faim,
## sauvage : jours sans manger, sans enclos ; porte : jours d'attente d'un petit ; lait : ce qu'elle donne ce jour ;
## toison : jours de laine poussée.
var etat := {"n": 0, "femelle": true, "suit": -1, "ne": true, "petit": false, "age": 0, "faim": 0, "sauvage": 0, "porte": 0, "lait": 0, "toison": 0, "jour": 0}
var passe_portes := false        # menée, elle passe les portes des clôtures ; seule, jamais
var _def_base: Dictionary = {}
var _en_enclos := false
var _part := Vector2.ZERO        # elle s'en va pour de bon, dans cette direction
var _joie := 0.0


func devenir(e: Dictionary) -> void:
	etat.merge(e, true)
	passe_portes = int(etat["suit"]) >= 0
	_origine = position
	_cible = position
	habiller()
	if e.has("regard") and sprite != null:
		sprite.flip_h = bool(e["regard"])
	etat.erase("regard")
	_en_enclos = not Elevage.enclos(carte, position).is_empty()


## Son dessin selon ce qu'elle est : l'ancêtre sauvage, l'adulte ou le petit, dans sa robe.
func habiller() -> void:
	if _def_base.is_empty():
		_def_base = def
	var el: Dictionary = _def_base["elevage"]
	def = _def_base.duplicate()
	if not etat["ne"]:
		def["sprite"] = Donnees.objets[el["de"]]["sprite"]
		def["nom"] = el["nom_sauvage"]
	else:
		var robes: Array = el["robes_petit" if etat["petit"] else "robes"]
		def["sprite"] = _def_base["sprite"].merged(el["sprite_petit"] if etat["petit"] else {}, true).merged(robes[hash([Etat.graine, "robe", int(etat["n"])]) % robes.size()], true)
		def["nom"] = el["nom_petit"] if etat["petit"] else _def_base["nom"]
	var miroir := sprite != null and sprite.flip_h
	if sprite != null:
		remove_child(sprite)
		sprite.queue_free()
	sprite = FabriqueSprites.creer(def["sprite"])
	sprite.flip_h = miroir
	_offset_sol = sprite.offset.y
	_largeur = float(def["sprite"]["cadre"][0])
	_portee_dessin = -1.0
	add_child(sprite)
	move_child(sprite, 0)
	_desynchroniser()
	queue_redraw()


func rester() -> void:
	etat["suit"] = -1
	passe_portes = false
	_origine = position
	_cible = position
	_pause = 1.0


## Chaque seconde : vient-elle d'entrer dans un enclos ? Elle s'y installe d'elle-même, sans autre geste.
func voir_enclos() -> void:
	var dedans := not Elevage.enclos(carte, position).is_empty()
	if dedans and not _en_enclos:
		if int(etat["suit"]) >= 0:
			rester()
			montrer_joie()
		Etat.signaler("bete_enclos")
	_en_enclos = dedans


func en_enclos() -> bool:
	return _en_enclos


## Le chien prévient : il se tourne vers le danger et sa voix porte.
func aboyer(vers: Vector2) -> void:
	_animer("idle", vers - position)
	Sons.moment("aboie", position, str(def["id"]))
	Etat.alerter(0, Elevage.texte("aboie"))


func montrer_joie() -> void:
	_joie = 2.5
	queue_redraw()


# ------------------------------------------------------------------ gestes
func verifier(meneur := true) -> Dictionary:
	if abattue:
		return super.verifier(meneur)
	# le meneur ouvre sa fenêtre (Partie.agir_sur) ; un villageois éleveur vient la traire ou prendre sa laine
	return {"ok": meneur or Elevage.traite_possible(self) or Elevage.tonte_possible(self), "raison": ""}


func donne() -> Dictionary:
	var el: Dictionary = _def_base.get("elevage", {})
	return _butin if abattue else el.get("lait", el.get("toison", {}))


func _agir(acteur_id: int, meneur: bool) -> void:
	if abattue:
		super._agir(acteur_id, meneur)
	elif not meneur:
		Elevage.traire(self)
		Elevage.tondre(self)


## Elle tombe et se dépèce comme une bête chassée ; un petit, ou une bête maigre, donne moins.
func abattre() -> void:
	rester()
	for id in _def_base["elevage"]["butin"]:
		_butin[id] = maxi(1, int(_def_base["elevage"]["butin"][id]) / (3 if etat["petit"] else 1))
	_carcasse_s = float(Chasse.reglages("reaction").get("carcasse_s", 360))
	_tomber(true)


# ------------------------------------------------------------------ sa vie
func s_en_aller() -> void:
	passe_portes = true
	_part = Vector2.from_angle(_rng.randf() * TAU)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(self, "modulate:a", 0.0, 1.0)
	tw.tween_callback(queue_free)


func _bouger(delta: float) -> void:
	if _joie > 0.0:
		_joie -= delta
		queue_redraw()
	if _reseau_s > 0.0:
		_suivre_reseau(delta)
		return
	if Etat.invite:
		_animer("idle", Vector2.ZERO)      # c'est l'hôte qui la fait vivre
		return
	if _part != Vector2.ZERO:
		_animer("fuite", _part if _contourner(_part, 70.0 * delta, true) == Vector2.ZERO else _part)
		return
	if int(etat["suit"]) >= 0 and _suivre(delta):
		return
	_flaner(delta)


## Elle trotte derrière celui qui la mène. Faux : il n'est plus là, elle reste où elle est.
func _suivre(delta: float) -> bool:
	var h: Node2D = carte.heros.partie.humains.get(int(etat["suit"])) if carte.heros != null and carte.heros.partie != null else null
	var s := Elevage.conf("suivre")
	if h == null or not is_instance_valid(h):
		rester()
		return false
	var vers := h.position - position
	if not carte.au_grand_air(h.position) or vers.length() > float(s["perdu_px"]):
		_animer("idle", Vector2.ZERO)      # elle attend qu'il revienne la chercher
		return true
	# plusieurs bêtes menées viennent de côtés différents, sans se marcher dessus
	var place := h.position + Vector2.from_angle(float(int(etat["n"]) * 137 % 360) * PI / 180.0) * _largeur * 0.3
	vers = place - position
	var ecart := float(s["ecart_px"]) + _largeur * 0.25
	if vers.length() < ecart * (1.4 if sprite.animation.begins_with("idle") else 1.0):
		_animer("idle", vers)
		return true
	var marche := float(h.get("vitesse"))
	var v := marche * float(s["allure"]) * (1.6 if vers.length() > ecart * 3.0 else 1.0)
	var d := _contourner(vers.normalized(), minf(v * delta, vers.length()), true)
	_animer("idle" if d == Vector2.ZERO else ("fuite" if v > marche * 1.5 else "marche"), vers if d == Vector2.ZERO else d)
	return true


func _flaner(delta: float) -> void:
	_pause -= delta
	if _pause > 0.0:
		_animer("idle", Vector2.ZERO)
		return
	var vers := _cible - position
	if vers.length() < 2.0:
		var c: Dictionary = def["comportement"]
		var e := Elevage.conf("errance")
		_pause = _rng.randf_range(float(c["pause_s"][0]), float(c["pause_s"][1]))
		var autour := position if _en_enclos else _origine
		_cible = autour + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * float(e["dedans_px" if _en_enclos else "rayon_px"])
		return
	var d := _contourner(vers.normalized(), minf(float(def["comportement"]["vitesse_px_s"]) * delta, vers.length()))
	if d == Vector2.ZERO:
		_cible = position
	else:
		_animer("marche", d)
		_cible = _cible if position.distance_to(_cible) < vers.length() + 1.0 else position


# ------------------------------------------------------------------ dessin
## Au-dessus d'elle : la joie d'un instant, sinon ce qu'il faut savoir (du lait à prendre, la faim, pas d'enclos).
func _signe() -> String:
	if _joie > 0.0:
		return "ui/coeur.png"
	if int(etat["faim"]) > 0:
		return "ui/besoin_nourriture.png"
	if Elevage.traite_possible(self):
		return "ui/ressources/lait.png"
	if Elevage.tonte_possible(self):
		return "ui/ressources/laine.png"
	if int(etat["sauvage"]) > 0:
		return "ui/icone_barriere.png"
	return ""


func a_dire() -> bool:
	return super.a_dire() or not abattue and sprite != null and _signe() != ""


func dessiner_signes(sur: CanvasItem, haut: float) -> void:
	super.dessiner_signes(sur, haut)
	var s := _signe() if not abattue and sprite != null else ""
	if s != "":
		_pastille(sur, Donnees.texture(s), Vector2(0, haut - 10.0))


# ------------------------------------------------------------------ sauvegarde, jeu à plusieurs
func vers_dict() -> Dictionary:
	var d := super.vers_dict()
	d["elevage"] = etat.duplicate()
	return d


func depuis_dict(d: Dictionary) -> void:
	if d.get("elevage") is Dictionary:
		var e := {}
		for cle_e in d["elevage"]:
			if etat.has(cle_e):
				e[cle_e] = bool(d["elevage"][cle_e]) if etat[cle_e] is bool else int(d["elevage"][cle_e])
		devenir(e)
	super.depuis_dict(d)
