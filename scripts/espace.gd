extends Node2D
## La conquête de l'espace (docs/moderne.md, data/espace.json) : on lance des missions depuis le centre spatial,
## des colonies grandissent sur la Lune, sur Mars puis autour d'une autre étoile, et c'est la victoire.
## La fusée se tient sur son pas de tir et décolle sous les yeux du joueur. Fenêtre : scripts/fenetre_espace.gd.
## État : Etat.cite["espace"] = {"faites": [ids], "vols": [{"id", "reste", "total"}], "colonies": {astre: habitants}, "gagne"}.

signal change

const EN_FLAMMES := ["allumage", "montee", "descente"]

var cite: Node2D = null
var partie: Node = null
var _ciel: Node2D = null             # la fusée, ses flammes et sa fumée, rangées avec le pas de tir
var _temps := 0.0
var _phase := "prete"                # prete, allumage, montee, attente, descente
var _depuis := 0.0
var _pas: Node = null                # le centre spatial, cherché deux fois par seconde
var _attente := 0.0
var _dessin := ""                    # la fusée qui vole en ce moment


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p


static func conf() -> Dictionary:
	return Donnees.espace


func etat() -> Dictionary:
	if not Etat.cite.has("espace"):
		Etat.cite["espace"] = {"faites": [], "vols": [], "colonies": {}, "gagne": false}
	return Etat.cite["espace"]


func _sait(id: String) -> bool:
	return Technologies.etat(id) == Technologies.MAITRISEE


func connu() -> bool:
	return cite.existe() and _sait(str(conf()["savoir"]))


static func mission(id: String) -> Dictionary:
	for m in conf()["missions"]:
		if m["id"] == id:
			return m
	return {}


func faite(id: String) -> bool:
	return id in etat()["faites"]


func en_vol(id: String) -> Dictionary:
	for v in etat()["vols"]:
		if v["id"] == id:
			return v
	return {}


## Les missions d'un astre qu'on sait mener, et les réussies ; la plus récente à tenter d'abord.
func missions(astre: String) -> Array:
	return conf()["missions"].filter(func(m): return m["astre"] == astre and (faite(m["id"]) or _sait(str(m["technologie"]))))


func habitants(astre: String) -> int:
	return int(etat()["colonies"].get(astre, 0.0))


## Ce que la colonie peut loger : la plus grande installation compte.
func places(astre: String) -> int:
	var n := 0
	for m in conf()["missions"]:
		if m["astre"] == astre and faite(m["id"]):
			n = maxi(n, int(m.get("places", 0)))
	return n


## Le visage de Mars, qui change pendant qu'on la verdit.
func image_de(astre: Dictionary) -> String:
	if not astre.has("images"):
		return str(astre["image"])
	var etape := 0
	for m in conf()["missions"]:
		if m["astre"] != astre["id"] or not m.has("etape"):
			continue
		var v := en_vol(m["id"])
		if faite(m["id"]):
			etape = maxi(etape, int(m["etape"]))
		elif not v.is_empty() and float(v["reste"]) < float(v["total"]) * 0.5:
			etape = maxi(etape, int(m["etape"]) - 1)
	return str(astre["images"][etape])


## Ce que les missions réussies ajoutent à la cité (cite.gd apport).
func effet(cle: String) -> float:
	var f := 1.0
	for id in etat()["faites"] if cite.existe() else []:
		f *= float(mission(id).get("effets", {}).get(cle, 1.0))
	return f


func pas_de_tir() -> Node:
	for o in partie.camp.batiments():
		if o.def["id"] == str(conf()["batiment"]):
			return o
	return null


# ------------------------------------------------------------------ lancer
## Pourquoi on ne peut pas lancer cette mission, ou "".
func refus(id: String) -> String:
	var r: Dictionary = conf()["textes"]["refus"]
	var m := mission(id)
	var pas := pas_de_tir()
	if m.is_empty() or pas == null:
		return str(r["batiment"])
	if faite(id):
		return str(r["faite"])
	if not en_vol(id).is_empty():
		return str(r["en_vol"])
	if not _sait(str(m["technologie"])):
		return str(r["savoir"]) % str(Donnees.technologies_par_id[m["technologie"]]["nom"])
	for a in m.get("apres", []):
		if not faite(a):
			return str(r["apres"]) % str(mission(a)["nom"])
	if partie.camp.arrete(pas):
		return str(r["courant"])
	if etat()["vols"].size() >= int(conf()["vols_max"]):
		return str(r["vols"])
	if not Etat.creatif and cite.population() < int(m.get("gens", 0)) * 3:
		return str(r["gens"]) % int(m["gens"])
	var manque := Marine.manque_de(cite, m["cout"])
	if not manque.is_empty():
		return str(r["manque"]) % ", ".join(manque.map(func(x): return Donnees.nom_ressource(x)))
	return ""


func lancer(id: String) -> bool:
	if refus(id) != "":
		return false
	if Etat.invite:
		Etat.pour_hote.emit("espace", [id], false)
		return true
	var m := mission(id)
	if not Etat.creatif:
		for x in m["cout"]:
			for i in int(m["cout"][x]):
				cite._puiser(x)
		if not m.get("retour", false):
			Etat.cite["population"] = float(Etat.cite["population"]) - int(m.get("gens", 0))
	var jours := float(conf()["creatif_jours"] if Etat.creatif else m["jours"])
	etat()["vols"].append({"id": id, "reste": jours, "total": jours})
	cite._memo.clear()
	cite.prevenir(str(conf()["textes"]["depart"]) % str(m["nom"]))
	Etat.signaler("fusee_lancee")
	_dessin = str(m.get("vaisseau", _fusee()["dessin"]))
	_passer("allumage")
	change.emit()
	return true


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	if not connu():
		return
	var e := etat()
	for v in e["vols"].duplicate():
		v["reste"] = float(v["reste"]) - dj
		if float(v["reste"]) <= 0.0:
			e["vols"].erase(v)
			_arriver(mission(v["id"]))
	for id in e["faites"]:
		var produit: Dictionary = mission(id).get("par_jour", {})
		for x in produit:
			var du: Dictionary = e.get_or_add("du", {})
			du[x] = float(du.get(x, 0.0)) + float(produit[x]) * dj
			if float(du[x]) >= 1.0:
				cite.diplomatie._a_la_reserve({x: int(du[x])})
				du[x] = fposmod(float(du[x]), 1.0)
	for a in e["colonies"]:
		var n := float(e["colonies"][a])
		e["colonies"][a] = minf(maxf(n, places(a)), n + n * float(conf()["colonies"]["croissance"]) * dj)
	_verifier_la_victoire()


func _arriver(m: Dictionary) -> void:
	if m.is_empty():
		return
	var e := etat()
	e["faites"].append(m["id"])
	if m.has("rapporte"):
		cite.diplomatie._a_la_reserve(m["rapporte"])
	if m.has("habitants"):
		e["colonies"][m["astre"]] = float(e["colonies"].get(m["astre"], 0.0)) + float(m["habitants"])
	cite._memo.clear()
	if m.has("evenement"):
		Etat.signaler(str(m["evenement"]))
	cite.prevenir(str(conf()["textes"]["arrivee"]) % str(m["nom"]))
	change.emit()


## Des colonies vivantes sur d'autres planètes : la victoire, une seule fois, et la partie continue.
func _verifier_la_victoire() -> void:
	var v: Dictionary = conf()["victoire"]
	if etat()["gagne"] or not v["habitants"].keys().all(func(a): return habitants(a) >= int(v["habitants"][a])):
		return
	etat()["gagne"] = true
	Etat.signaler("victoire")
	partie.hud.celebrer(v["celebration"])
	change.emit()


# ------------------------------------------------------------------ le décollage, vu sur la carte
func _fusee() -> Dictionary:
	for f in conf()["vaisseaux"]:
		if not f.has("technologie") or _sait(str(f["technologie"])):
			return f
	return conf()["vaisseaux"][-1]


func _passer(phase: String) -> void:
	_phase = phase
	_depuis = 0.0
	if is_instance_valid(_pas):
		Sons.moment("fusee_" + phase, _pas.global_position)


func _process(delta: float) -> void:
	if cite == null or not connu():
		return
	_temps += delta
	_depuis += delta
	var c: Dictionary = conf()["pas_de_tir"]
	match _phase:
		"allumage":
			if _depuis >= float(c["allumage_s"]):
				_passer("montee")
		"montee":
			if _depuis >= float(c["vol_s"]):
				_passer("attente")
		"attente":
			if _depuis >= float(c["attente_s"]):
				_dessin = ""
				_passer("descente" if _fusee().get("revient", false) else "prete")
		"descente":
			if _depuis >= float(c["descente_s"]):
				_passer("prete")
	_attente -= delta
	if _attente <= 0.0 or not is_instance_valid(_pas):
		_attente = 0.5
		_pas = pas_de_tir()
	_suivre_le_pas_de_tir()


## Posée, la fusée est rangée avec son bâtiment (ce qui est devant la cache) ; en l'air, elle passe devant tout.
func _suivre_le_pas_de_tir() -> void:
	if _pas == null:
		return
	if not is_instance_valid(_ciel) or _ciel.get_parent() != _pas:
		_ciel = Node2D.new()
		_ciel.draw.connect(_dessiner)
		_pas.add_child(_ciel)
	_ciel.z_index = 0 if _phase == "prete" else 41
	_ciel.queue_redraw()


## Hauteur de la fusée au-dessus de son pas de tir, en unités.
func hauteur() -> float:
	var c: Dictionary = conf()["pas_de_tir"]
	match _phase:
		"montee":
			return float(c["montee_u"]) * pow(_depuis / float(c["vol_s"]), 2.2)
		"descente":
			return float(c["montee_u"]) * pow(1.0 - _depuis / float(c["descente_s"]), 2.0)
	return 0.0


func _dessiner() -> void:
	var c: Dictionary = conf()["pas_de_tir"]
	var pied := Vector2(float(c["x"]), float(c["y"]))
	if _phase != "attente":
		var t := Donnees.texture(_dessin if _dessin != "" else str(_fusee()["dessin"]))
		var u_px := 1.0 / Donnees.ECHELLE_ART
		var secousse := roundf(sin(_temps * 47.0)) * u_px if _phase == "allumage" else 0.0
		var p := ((pied + Vector2(secousse, -hauteur())) / u_px).round() * u_px
		if _phase in EN_FLAMMES:
			_flammes(p, c)
		_ciel.draw_texture(t, p - Vector2(floorf(t.get_width() / 2.0), t.get_height()))
	if _phase in EN_FLAMMES or _phase == "attente":
		_fumee(pied, c)


func _flammes(p: Vector2, c: Dictionary) -> void:
	var t := Donnees.texture(str(c["flammes"]))
	var n := int(c["images"])
	var taille := Vector2(t.get_width() / float(n), t.get_height())
	var force := minf(1.0, _depuis / 0.8)
	if _phase == "descente":
		force = 0.7
	var long := roundf(taille.y * (0.35 if _phase == "allumage" else 0.9) * force)
	_ciel.draw_texture_rect_region(t, Rect2(p - Vector2(taille.x / 2.0, 3.0), Vector2(taille.x, long)),
		Rect2(Vector2(taille.x * (int(_temps * float(c["fps"])) % n), 0.0), taille))


## Un nuage qui s'étale au pied de la tour quand la fusée est proche, puis se dissipe.
func _fumee(pied: Vector2, c: Dictionary) -> void:
	var f: Dictionary = c["fumee"]
	var planche := Donnees.texture(str(f["dessin"]))
	var cote := planche.get_height()
	var tailles := int(float(planche.get_width()) / cote)
	var age := _depuis                     # le nuage naît quand la fusée s'allume, ou quand elle arrive au sol
	match _phase:
		"montee":
			age += float(c["allumage_s"])
		"attente":
			age += float(c["allumage_s"]) + float(c["vol_s"])
		"descente":
			age -= float(c["descente_s"]) * 0.75
	var vie := float(f["vie_s"])
	var fin := float(c["allumage_s"]) + float(c["vol_s"]) * 0.45      # au-delà, plus rien ne souffle au sol
	for i in int(f["bouffees"]):
		var part := float(i) / float(f["bouffees"])
		var ne := part * vie
		var tours := floorf((age - ne) / vie)
		if tours < 0.0 or ne + tours * vie > fin:
			continue
		var u := (age - ne - tours * vie) / vie
		var angle := part * TAU * 5.0 + tours
		var p := pied + Vector2(cos(angle) * float(f["large_u"]) * sqrt(u), sin(angle) * float(f["large_u"]) * 0.42 * sqrt(u) - 26.0 * u * u)
		var force := 0.95 * smoothstep(0.0, 0.04, u) * (1.0 - u * u)
		_ciel.draw_texture_rect_region(planche, Rect2((p - Vector2.ONE * cote / 2.0).round(), Vector2.ONE * cote),
			Rect2(mini(int((0.35 + u) * tailles), tailles - 1) * cote, 0, cote, cote), Color(1, 1, 1, force))
