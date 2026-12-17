extends Node
## Une tentative : génère le monde depuis la graine, place l'humain, relie l'interface,
## exécute actions et recettes (définies en JSON), gère sauvegarde, vitesse, pause et défaite.

const ScMonde := preload("res://scenes/monde.tscn")
const ScHumain := preload("res://scenes/humain.tscn")
const ScHud := preload("res://scenes/hud.tscn")
const VITESSES := [1.0, 2.0, 4.0]
const SAUVEGARDE_AUTO_S := 60.0

var monde: Node2D
var humain: Node2D
var camera: Camera2D
var hud: CanvasLayer
var vitesse_index := 0
var _depuis_sauvegarde := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud = ScHud.instantiate()
	add_child(hud)
	hud.partie = self
	Etat.mort.connect(_sur_mort)
	Technologies.technologie_maitrisee.connect(_sur_maitrise)
	var sauvegarde := Etat.lire_sauvegarde()
	if sauvegarde.is_empty():
		nouvelle_partie(Etat.graine_neuve())
	else:
		charger(sauvegarde)


func nouvelle_partie(graine: int) -> void:
	await _construire_et_lancer(graine)


func _construire(graine: int) -> void:
	if monde:
		monde.queue_free()
		await monde.tree_exited
	var desc := GenerateurMonde.generer(graine, Donnees)
	monde = ScMonde.instantiate()
	add_child(monde)
	move_child(monde, 0)
	monde.construire(desc)
	humain = ScHumain.instantiate()
	monde.add_child(humain)
	camera = Camera2D.new()
	humain.add_child(camera)
	camera.limit_left = 0
	camera.limit_right = monde.largeur
	camera.limit_top = 0
	camera.limit_bottom = 270
	camera.offset = Vector2(0, 0)
	camera.make_current()


func _cadrer() -> void:
	# la caméra suit le personnage en x et garde l'horizon fixe
	camera.position = Vector2(0, 135 - humain.position.y)


func _process(delta: float) -> void:
	if humain and camera:
		_cadrer()
	_depuis_sauvegarde += delta
	if _depuis_sauvegarde >= SAUVEGARDE_AUTO_S and Etat.vivant:
		sauvegarder()


# ------------------------------------------------------------------ actions
func agir_sur(o: Node) -> void:
	if not is_instance_valid(o) or not o.est_interactif():
		return
	var v: Dictionary = o.verifier()
	if not v["ok"]:
		Etat.dire(v["raison"])
		return
	humain.geste(float(o.def.get("duree_usage", 1.0)), o.agir, o.position.x)


func agir_le_plus_proche() -> void:
	if humain.occupe():
		return
	var o = monde.objet_proche(humain.position.x, humain.portee)
	if o:
		agir_sur(o)


func toucher_monde(point: Vector2) -> void:
	if humain.occupe():
		return
	var o = monde.objet_sous(point)
	if o:
		hud.marquer_cible(o)
		humain.aller_agir(o)
	else:
		humain.aller_vers(point.x)


func recettes_visibles() -> Array:
	var res := []
	for r in Donnees.recettes:
		var req: Dictionary = r.get("requiert", {})
		if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req["etats"]):
			continue
		res.append(r)
	return res


func verifier_recette(r: Dictionary) -> Dictionary:
	if r.has("pres_de") and monde.objet_place_proche(r["pres_de"], humain.position.x, 40.0) == null:
		return {"ok": false, "raison": "Il faut être près d'un " + Donnees.objets[r["pres_de"]].get("nom", r["pres_de"])}
	if not Etat.possede(r.get("cout", {})):
		return {"ok": false, "raison": "Il manque : " + Etat.manquants(r["cout"])}
	return {"ok": true, "raison": ""}


func fabriquer(r: Dictionary) -> void:
	if humain.occupe():
		return
	var v := verifier_recette(r)
	if not v["ok"]:
		Etat.dire(v["raison"])
		return
	Etat.retirer(r.get("cout", {}))
	humain.geste(float(r.get("duree", 1.0)), func(): _terminer_recette(r))


func _terminer_recette(r: Dictionary) -> void:
	if r.has("produit"):
		Etat.ajouter(r["produit"])
		Etat.dire("+ " + Donnees.texte_cout(r["produit"]))
	if r.has("place_objet"):
		var dx := 14.0 if not humain.sprite.flip_h else -14.0
		monde.placer_objet(r["place_objet"], humain.position.x + dx)
	if r.has("evenement"):
		Etat.signaler(r["evenement"])


func manger() -> void:
	var nom := Etat.manger()
	Etat.dire("Mangé : " + nom if nom != "" else "Rien à manger dans le stock.")


func _sur_maitrise(id: String) -> void:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var trace = t.get("effets", {}).get("trace")
	if trace and monde:
		monde.traces.ajouter(trace, monde.desc["camp_x"] + 20)
	hud.ouvrir_fiche(id)


# ------------------------------------------------------------------ vitesse, pause
func changer_vitesse() -> void:
	vitesse_index = (vitesse_index + 1) % VITESSES.size()
	Engine.time_scale = VITESSES[vitesse_index]
	Etat.dire("Vitesse ×%d" % int(VITESSES[vitesse_index]))


func vitesse_actuelle() -> int:
	return int(VITESSES[vitesse_index])


# ------------------------------------------------------------------ sauvegarde
func sauvegarder() -> void:
	_depuis_sauvegarde = 0.0
	if not Etat.vivant or monde == null:
		return
	var c := {"etat": Etat.vers_dict(), "technologies": Technologies.vers_dict(),
		"monde": monde.vers_dict(), "humain_x": humain.position.x}
	if Etat.ecrire_sauvegarde(c):
		Etat.dire("Partie sauvegardée.")


func charger(c: Dictionary = {}) -> void:
	if c.is_empty():
		c = Etat.lire_sauvegarde()
	if c.is_empty():
		Etat.dire("Aucune sauvegarde.")
		return
	get_tree().paused = false
	Etat.depuis_dict(c["etat"])
	Technologies.depuis_dict(c["technologies"])
	await _construire(Etat.graine)
	monde.depuis_dict(c["monde"])
	humain.configurer(monde, float(c["humain_x"]))
	_cadrer()
	hud.initialiser()
	Etat.dire("Partie reprise (graine %d)." % Etat.graine)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		sauvegarder()


func _sur_mort(cause: String) -> void:
	Etat.effacer_sauvegarde()
	var nom := cause
	for b in Donnees.besoins:
		if b["id"] == cause:
			nom = b["nom"].to_lower()
	hud.afficher_defaite(nom)


func nouvelle_tentative(meme_graine: bool) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	vitesse_index = 0
	var g := Etat.graine if meme_graine else Etat.graine_neuve()
	await _construire_et_lancer(g)


func _construire_et_lancer(g: int) -> void:
	Etat.nouvelle_partie(g)
	Technologies.reinitialiser()
	await _construire(g)
	humain.configurer(monde, monde.desc["camp_x"])
	_cadrer()
	hud.initialiser()
	Etat.dire("Graine %d. Un humain seul, à l'aube." % g)
