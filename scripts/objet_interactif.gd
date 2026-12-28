extends Node2D
## Objet préfabriqué générique, entièrement décrit par sa définition JSON (data/objets/) :
## sprite, plan, action, coût, ressource, besoins, épuisement, repousse, trace, lumière, comportement.

var def: Dictionary = {}
var index: int = -1          # rang dans le monde généré (-1 : objet posé par le joueur)
var monde: Node = null
var sprite: AnimatedSprite2D = null
var _anim_depart := ""
var usages: int = 0
var epuise := false
var repousse_restante := 0.0
var restes := 0                   # cueillettes « de restes » encore possibles sur l'objet épuisé (branches d'un buisson dépouillé)
var vie := -1.0              # durée de vie restante (feu), -1 : illimitée
var selectionne := false : set = _set_selectionne

var _lumiere: PointLight2D = null
var _rng := RandomNumberGenerator.new()
var _x_origine := 0.0
var _cible_errance := 0.0
var _pause_errance := 0.0
var _t := 0.0
var _peur := "calme"          # calme, alerte, fuite, cache
var _cache_restant := 0.0
var _terrier: Sprite2D = null
var _alt := 0.0               # hauteur de vol au-dessus du sol (oiseaux qui s'envolent)
var _sens_envol := 1.0
var _traque := false          # prédateur lancé sur sa proie
var _recharge := 0.0          # délai avant la prochaine morsure
var _recul := 0.0             # prédateur repoussé (cris, feu) : il s'éloigne pendant ce temps
var _au_fond := false         # fuite vers l'arrière-plan en cours
var _fond_t := 0.0
var _frayeurs := 0
var _vol_x := INF             # abscisse exacte pendant l'envol et le retour
var _eau: Dictionary = {}     # étendue d'eau où nage un poisson
var _nage_x := 0.0
var _nage_sens := 1.0
var _nage_y := 0.0
var batiment: Batiment = null   # ce bâtiment (bloc « batiment » des données), ou null
var abri_de: Batiment = null    # poste de travail : le bâtiment qui le contient
var gisement: Dictionary = {}    # roche à miner : minerai et teneur tirés de la graine (scripts/minage.gd)
var minage_reste: Dictionary = {} # fractions de pierre et de minerai pas encore détachées


func configurer(d: Dictionary, idx: int, x: float, m: Node) -> void:
	def = d
	index = idx
	monde = m
	_x_origine = x
	position = Vector2(round(x), round(monde.hauteur_sol(x)))
	var decl: Dictionary = def["sprite"]
	# « variantes » : plusieurs feuilles possibles (ex. 20 entrées de grotte) ; le choix dérive de la
	# graine du monde et du rang de l'objet, donc il est toujours le même pour une partie
	if decl.has("variantes"):
		var vs: Array = decl["variantes"]
		decl = decl.duplicate()
		decl["feuille"] = vs[posmod(hash([Etat.graine, idx, "variante"]), vs.size())]
	sprite = FabriqueSprites.creer(decl)
	if def.get("derriere", false):
		z_index = -4   # en arrière-plan : derrière le décor, les plantes et les personnages
		# son pied est dessiné sous le sol : on l'enfonce, le sol (devant) recouvre la base. Le seuil
		# se cale sur le point le plus haut du sol sous l'ouverture (« seuil_px », demi-largeur) :
		# l'ouverture, prolongée sous terre, touche alors le sol de chaque côté même en pente.
		var an: Dictionary = def.get("ancrage_sol", {})
		var demi_seuil := float(an.get("seuil_px", 0))
		for k in 9:
			position.y = minf(position.y, round(monde.hauteur_sol(x - demi_seuil + 2.0 * demi_seuil * k / 8.0)))
		position.y += float(an.get("enfoncement_px", 0))
	_anim_depart = sprite.animation
	add_child(sprite)
	if _pose_au_sol():
		_epouser_le_sol()
	if def.has("duree_vie_s"):
		vie = float(def["duree_vie_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if def.has("lumiere"):
		_creer_lumiere(def["lumiere"])
	if def.has("comportement"):
		# l'errance dérive de la graine du monde et du rang de l'objet : reproductible
		_rng.seed = hash([Etat.graine, idx, x, "errance"])
		_cible_errance = x
		var cr: Dictionary = def["comportement"].get("craintif", {})
		if cr.has("terrier"):
			_terrier = Sprite2D.new()
			_terrier.texture = Donnees.texture(cr["terrier"])
			_terrier.centered = false
			_terrier.offset = Vector2(-_terrier.texture.get_width() / 2, -_terrier.texture.get_height() + 2)
			_terrier.z_index = -1
			# Le terrier appartient au décor, pas à l'animal : il est posé à côté de lui
			# (même parent) pour rester visible quand l'animal s'y cache ou est chassé.
			var porteur: Node = get_parent() if get_parent() else self
			porteur.add_child(_terrier)
			_terrier.global_position = Vector2(round(x), round(monde.hauteur_sol(x)))
	sprite.frame = (idx if idx >= 0 else 0) % max(1, sprite.sprite_frames.get_frame_count(sprite.animation))
	if def.has("aquatique"):
		_entrer_dans_l_eau(x)
	# les plantes ne s'agitent plus en boucle : elles plient au vent (shader de saison, data/meteo.json)
	var souplesse := float(Donnees.meteo.get("vent", {}).get("souplesse", {}).get(def.get("categorie", ""), 0.0))
	if souplesse > 0.0 and not def.has("comportement"):
		sprite.set_meta("souplesse", souplesse)
		sprite.stop()
		sprite.frame = 0
	if def.has("minage"):
		Minage.preparer(self)
		# un savoir maîtrisé peut révéler un gisement caché (le cuivre après la poterie)
		Technologies.technologie_maitrisee.connect(_sur_maitrise_minage)
	if def.has("batiment"):
		batiment = Batiment.new()
		add_child(batiment)
		batiment.configurer(self)


## Objet immobile posé par terre (roche, arbre, buisson…) : il épouse la pente.
## Réglable par objet : « ancrage_sol » : {"suivre_pente": bool, "enfoncement_px": n, "assise": part de
## la largeur qui repose au sol}. Par défaut actif pour tout objet immobile.
func _pose_au_sol() -> bool:
	if not def.get("ancrage_sol", {}).get("suivre_pente", true):
		return false
	return not (def.has("comportement") or def.has("aquatique") or def.has("batiment") or def.get("derriere", false)
			or def.get("plan", "") == "cadrage" or def.get("action", "") == "boire")


## Sur une pente, une base plate flotterait du côté qui descend : on enfonce l'objet jusqu'au point
## le plus bas du sol sous lui (plus « enfoncement_px »), puis on redessine devant sa base la terre
## et l'herbe là où le sol est plus haut que lui. La pierre paraît prise dans le sol.
func _epouser_le_sol() -> void:
	var an: Dictionary = def.get("ancrage_sol", {})
	var demi := float(def["sprite"]["cadre"][0]) * 0.5 * GenerateurMonde.assise(def)
	var bas := -INF
	for k in 9:
		bas = maxf(bas, monde.hauteur_sol(position.x - demi + 2.0 * demi * k / 8.0))
	position.y = round(bas) + float(an.get("enfoncement_px", 1))
	var assise := Node2D.new()
	assise.z_index = 1
	add_child(assise)
	assise.draw.connect(_dessiner_assise.bind(assise))


func _dessiner_assise(n: Node2D) -> void:
	var demi := int(def["sprite"]["cadre"][0]) / 2
	for lx in range(-demi - 1, demi + 1):
		var gx := position.x + lx
		var ys: float = monde.hauteur_sol(gx + 0.5) - position.y
		if ys >= 0.5:
			continue
		var cols: Array = monde._couleurs_sol(monde._biome_sol(gx))
		var bas := 0.5
		n.draw_rect(Rect2(lx, ys, 1, bas - ys), cols[1])
		if bas - ys > 4.0:
			n.draw_rect(Rect2(lx, ys + 4.0, 1, bas - ys - 4.0), cols[2])
		n.draw_rect(Rect2(lx, ys, 1, 0.5), cols[0])
		# brins d'herbe qui mordent sur la pierre (déterministes)
		var g := hash([Etat.graine, int(gx), "assise"])
		if g % 3 == 0:
			var h := 0.5 * float(1 + (g >> 3) % 3)
			n.draw_rect(Rect2(lx + 0.5 * float((g >> 6) % 2), ys - h, 0.5, h), cols[(g >> 8) % 2])


func est_interactif() -> bool:
	# un bâtiment ne se touche que de dehors (pour y entrer) ; ses postes, seulement de dedans
	if batiment != null and batiment.ouvert:
		return false
	if abri_de != null and not abri_de.ouvert:
		return false
	if epuise:
		return restes > 0 and def.get("plan", "") == "jeu"
	return def.get("plan", "") == "jeu" and def.has("action") and _peur != "cache" and dans_sa_periode() and en_saison()


## Bloc « epuisement.restes » : ce qu'on peut encore tirer d'un objet épuisé qui reste en place
## (un buisson dont on a cueilli les baies donne encore des branches).
func _restes() -> Dictionary:
	return def.get("epuisement", {}).get("restes", {})


## Les plantes ne donnent qu'aux saisons listées dans « saisons_recolte ».
func en_saison() -> bool:
	if not def.has("saisons_recolte"):
		return true
	return Etat.saison().get("id", "") in def["saisons_recolte"]


## Un objet peut ne vivre que la nuit ou que le jour (« periode » : "nuit" ou "jour").
func dans_sa_periode() -> bool:
	var p: String = def.get("periode", "")
	return p == "" or (p == "nuit") == Etat.est_nuit()


func portee() -> float:
	return float(def.get("portee_action_px", 0))


func libelle() -> String:
	return def.get("libelle_action", def.get("nom", ""))


## meneur : le personnage que dirige le joueur, qui doit tenir l'outil EN MAIN (règle d'Axel du
## 20/12) ; un villageois qui travaille seul se sert des outils de la barre.
func verifier(meneur := true) -> Dictionary:
	if epuise:
		return {"ok": restes > 0, "raison": ""}
	if def.has("minage"):
		var vm := Minage.verifier(self, meneur)
		if not vm["ok"]:
			return vm
	var req: Dictionary = def.get("requiert", {})
	if req.has("debloque") and not Technologies.est_debloque(req["debloque"]):
		return {"ok": false, "raison": req.get("message", Langue.t("Impossible pour l'instant."))}
	if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req["etats"]):
		return {"ok": false, "raison": req.get("message", Langue.t("Impossible pour l'instant."))}
	# l'outil demandé, ou tout autre outil équipé qui sert au même geste (filet ou hameçon pour pêcher)
	# l'outil exigé doit être EN MAIN (règle d'Axel du 20/12), pas seulement dans la barre
	if req.has("outil") and not Etat.outil_pret(str(def.get("action", "")), str(req["outil"]), meneur):
		var ou := Etat.ou_est_outil(str(def.get("action", "")), str(req["outil"]))
		if ou != "":
			return Etat.outil_pas_en_main(ou)
		return {"ok": false, "raison": req.get("message_outil", Langue.t("Il manque un outil."))}
	# chaque geste outillé exige un outil équipé qui sert à ce geste (data/inventaire.json)
	var geste: String = def.get("action", "")
	var go: Dictionary = Donnees.inventaire.get("gestes_outilles", {}).get(geste, {})
	if not go.is_empty() and not def.has("minage") and not Etat.outil_pret(geste, "", meneur):
		var ou_g := Etat.ou_est_outil(geste)
		if ou_g != "":
			return Etat.outil_pas_en_main(ou_g)
		return {"ok": false, "raison": go.get("message", Langue.t("Il manque un outil."))}
	var cout: Dictionary = def.get("cout", {})
	if not Etat.possede(cout):
		return {"ok": false, "raison": Langue.t("Il manque : ") + Etat.manquants(cout)}
	return {"ok": true, "raison": ""}


func _sur_maitrise_minage(_id: String) -> void:
	if not epuise:
		Minage.apparence(self)


## Durée du geste : pour une roche, elle dépend de l'outil de minage.
func duree_usage() -> float:
	if epuise and restes > 0:
		return float(_restes().get("duree_usage", 1.0))
	var f: float = Etat.effet_outils(str(def.get("action", "")))["duree"]
	return float(def.get("duree_usage", 1.0)) * (Minage.facteur_duree(def) if def.has("minage") else 1.0) * f


func rect_clic() -> Rect2:
	var t := FabriqueSprites.taille(def["sprite"])
	var marge := 6.0
	return Rect2(global_position.x - t.x / 2 - marge, global_position.y - t.y - marge, t.x + 2 * marge, t.y + 2 * marge)


## Ce que rapporte le geste : la ressource de l'objet, multipliée par le rendement des outils
## équipés (arrondi au-dessus), plus leurs bonus (une lance rapporte plus de viande).
func _recolte() -> Dictionary:
	var ef: Dictionary = Etat.effet_outils(str(def.get("action", "")), def.get("gros", false))
	var r := {}
	for id in def.get("ressource", {}):
		r[id] = int(ceil(int(def["ressource"][id]) * float(ef["rendement"]) - 0.001))
	if def.has("ressource"):
		for id in ef["bonus"]:
			r[id] = int(r.get(id, 0)) + int(ef["bonus"][id])
	return r


## Appelé quand le membre acteur_id a fini le geste.
func agir(acteur_id: int) -> void:
	if not est_interactif() or not verifier()["ok"]:
		return
	if epuise:
		_recolter_restes()
		return
	Etat.retirer(def.get("cout", {}))
	var recolte := _recolte()
	Etat.ajouter(recolte)
	Etat.essayer("fait:" + str(def.get("action", "")))
	Etat.appliquer_besoins(def.get("effet_besoins", {}), acteur_id)
	if def.get("recrue", false):
		_recruter()
	if def.has("prolongation_s"):
		vie += float(def["prolongation_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if not recolte.is_empty():
		Etat.dire("+ " + Donnees.texte_cout(recolte))
	if def.has("minage"):
		Minage.coup(self)
	var pr: Dictionary = def.get("comportement", {}).get("predateur", {})
	if not pr.is_empty():
		_recul = float(pr.get("recul_s", 15))
		_traque = false
		Etat.dire(pr.get("message_effraye", ""))
	if def.has("evenement"):
		Etat.signaler(def["evenement"])
	var ep: Dictionary = def.get("epuisement", {})
	# un prédateur ne s'abat que sur la carte (objet_carte.gd) : ici, crier le fait seulement reculer
	if not ep.is_empty() and pr.is_empty():
		usages += 1
		if usages >= int(ep.get("apres_usages", 1)):
			_epuiser(true)
	if def.has("minage") and not epuise:
		Minage.apparence(self)


func _recolter_restes() -> void:
	var rs := _restes()
	var r: Dictionary = rs.get("ressource", {})
	Etat.ajouter(r)
	Etat.essayer("fait:restes")
	if not r.is_empty():
		Etat.dire("+ " + Donnees.texte_cout(r))
	if rs.has("evenement"):
		Etat.signaler(rs["evenement"])
	restes -= 1
	if restes <= 0:
		self.selectionne = false


func _recruter() -> void:
	var r: Dictionary = Donnees.population["rencontre"]
	var accepte := Etat.moyenne_besoins() >= float(r["besoins_min"])
	# une parure offerte convainc l'inconnu même quand la tribu va mal (échanges entre groupes)
	var cadeau: String = r.get("cadeau", "")
	if not accepte and cadeau != "" and Etat.possede({cadeau: 1}):
		Etat.retirer({cadeau: 1})
		Etat.essayer("fait:cadeau")
		accepte = true
	if accepte:
		monde.position_arrivee = position.x
		var id := Etat.ajouter_membre(-1)
		Etat.dire(r["message_accueil"] % Etat.membre(id)["nom"])
		if r.has("evenement_accueil"):
			Etat.signaler(r["evenement_accueil"])
	else:
		Etat.dire(r["message_refus"] % "L'inconnu")


func _epuiser(nouvelle_trace: bool) -> void:
	var ep: Dictionary = def.get("epuisement", {})
	epuise = true
	self.selectionne = false
	restes = int(ep.get("restes", {}).get("usages", 0)) if ep.has("animation_epuise") else 0
	if nouvelle_trace and ep.has("trace"):
		monde.traces.ajouter(ep["trace"], position.x)
	if ep.has("repousse_s"):
		repousse_restante = float(ep["repousse_s"])
	if ep.has("animation_epuise") and sprite.sprite_frames.has_animation(ep["animation_epuise"]):
		# la plante reste en place, dépouillée de ses fruits, jusqu'à la repousse
		_jouer(ep["animation_epuise"])
	else:
		visible = false


## Hors de la zone active (loin de l'écran et des membres), l'objet n'est plus animé à chaque image.
## À son réveil, il rattrape le temps de jeu écoulé : repousse, cachette, recul des prédateurs.
var _veille_depuis := -1.0


func mettre_en_veille(v: bool) -> void:
	if v == (_veille_depuis >= 0.0):
		return
	if v:
		_veille_depuis = Etat.temps_jeu
		set_process(false)
		return
	var dt := maxf(0.0, Etat.temps_jeu - _veille_depuis)
	_veille_depuis = -1.0
	set_process(true)
	# les délais finissent à la prochaine image, par le chemin normal de _process
	if repousse_restante > 0.0:
		repousse_restante = maxf(0.001, repousse_restante - dt)
	if _cache_restant > 0.0:
		_cache_restant = maxf(0.001, _cache_restant - dt)
	_recul = maxf(0.0, _recul - dt)
	_recharge = maxf(0.0, _recharge - dt)
	_pause_errance = maxf(0.0, _pause_errance - dt)
	if vie >= 0.0:
		vie = maxf(0.001, vie - dt)
	_t += dt


func _process(delta: float) -> void:
	_t += delta
	if not _eau.is_empty() and not epuise:
		_nager(delta)
	if epuise and repousse_restante > 0.0:
		repousse_restante -= delta
		if repousse_restante <= 0.0:
			epuise = false
			restes = 0
			usages = 0
			visible = true
			if sprite.sprite_frames.has_animation(_anim_depart):
				_jouer(_anim_depart)
			var ep: Dictionary = def.get("epuisement", {})
			if ep.has("trace"):
				monde.traces.retirer_a(ep["trace"], position.x)
	if vie >= 0.0 and not epuise:
		# la pluie use le feu plus vite (le temps de l'endroit : il ne pleut pas au désert)
		var m := Etat.meteo(monde._biome_sol(position.x))
		var usure := 1.0
		if m.has("usure_feu"):
			usure = lerpf(1.0, float(m["usure_feu"]), m["force"])
		vie -= delta * usure
		if vie <= 0.0:
			_fin_de_vie()
	if _lumiere:
		var l: Dictionary = def["lumiere"]
		var s := float(l.get("scintillement", 0.0))
		_lumiere.energy = float(l["energie"]) * (1.0 - s + s * (0.5 + 0.5 * sin(_t * 9.0) * sin(_t * 3.7 + 1.0)))
		if vie >= 0.0 and vie < 15.0:
			_lumiere.energy *= vie / 15.0
	if def.has("saisons_recolte") and not epuise:
		var ae: String = def.get("epuisement", {}).get("animation_epuise", "")
		var voulue := _anim_depart if en_saison() else ae
		if voulue != "" and sprite.animation != voulue and sprite.sprite_frames.has_animation(voulue):
			_jouer(voulue)
			if not en_saison():
				self.selectionne = false
	if def.has("periode") and not epuise and _peur != "cache":
		var actif := dans_sa_periode()
		if visible != actif:
			visible = actif
			if not actif:
				self.selectionne = false
	if def.has("comportement") and not epuise:
		if def["comportement"].get("type", "") == "voler":
			_voler()
		else:
			_errer(delta)


func _fin_de_vie() -> void:
	var f: Dictionary = def.get("fin_de_vie", {})
	if f.has("trace"):
		monde.traces.ajouter(f["trace"], position.x)
	Etat.dire(Langue.t("Le %s s'est éteint.") % def.get("nom", "feu"))
	monde.retirer_objet(self)


func _errer(delta: float) -> void:
	var c: Dictionary = def["comportement"]
	var pr: Dictionary = c.get("predateur", {})
	if not pr.is_empty() and _chasser(pr, delta):
		return
	var cr: Dictionary = c.get("craintif", {})
	if not cr.is_empty() and _craindre(cr, delta):
		return
	if _pause_errance > 0.0:
		_pause_errance -= delta
		if sprite.animation != "idle" and sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")
		return
	var dx := _cible_errance - position.x
	if abs(dx) < 1.0:
		_pause_errance = _rng.randf_range(float(c["pause_s"][0]), float(c["pause_s"][1]))
		_cible_errance = _x_origine + _rng.randf_range(-float(c["rayon_px"]), float(c["rayon_px"]))
		return
	if sprite.sprite_frames.has_animation("marche"):
		sprite.play("marche")
	var pas: float = sign(dx) * min(abs(dx), float(c["vitesse_px_s"]) * delta)
	var x := position.x + pas
	sprite.flip_h = dx < 0
	position = Vector2(x, round(monde.hauteur_sol(x)))


## Prédateur : il repère l'homme (de plus loin la nuit), le traque et le mord. Le feu le tient
## à distance, et on peut le faire reculer en criant (action « effrayer »).
func _chasser(pr: Dictionary, delta: float) -> bool:
	var feu_px := float(pr.get("peur_feu_px", 100))
	if _recul <= 0.0 and monde.objet_place_proche("feu_camp", position.x, feu_px) != null:
		_recul = 4.0
	var h: Node = monde.humain_proche(position.x)
	if _recul > 0.0:
		_recul -= delta
		_traque = false
		var sens := 1.0
		if h:
			sens = -signf(h.position.x - position.x)
		var feu: Node = monde.objet_place_proche("feu_camp", position.x, feu_px)
		if feu:
			sens = signf(position.x - feu.position.x)
		if sens == 0.0:
			sens = 1.0
		var xr: float = monde.borner(position.x, position.x + sens * float(pr["vitesse_traque_px_s"]) * delta, false)
		_courir(1.6)
		sprite.flip_h = sens < 0
		position = Vector2(xr, round(monde.hauteur_sol(xr)))
		if _recul <= 0.0:
			sprite.speed_scale = 1.0
			_x_origine = position.x
			_cible_errance = position.x
		return true
	if h == null:
		return false
	var d: float = abs(h.position.x - position.x)
	var portee_vue := float(pr["detection_px"]) * (float(pr.get("detection_nuit", 1.0)) if Etat.est_nuit() else 1.0)
	# l'homme près d'un feu est hors d'atteinte
	var abrite: bool = monde.objet_place_proche("feu_camp", h.position.x, feu_px) != null
	if abrite or d > portee_vue * (1.5 if _traque else 1.0):
		if _traque:
			_traque = false
			sprite.speed_scale = 1.0
			_x_origine = position.x
			_cible_errance = position.x
		return false
	if not _traque:
		_traque = true
		_recharge = 0.6
		Etat.dire(pr.get("message_approche", ""))
		Etat.signaler("predateur_approche")
	var dx: float = h.position.x - position.x
	sprite.flip_h = dx < 0
	if abs(dx) > float(pr.get("morsure_px", 12)):
		_courir(1.6)
		var x: float = position.x + signf(dx) * min(abs(dx), float(pr["vitesse_traque_px_s"]) * delta)
		position = Vector2(x, round(monde.hauteur_sol(x)))
		return true
	if sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
	_recharge -= delta
	if _recharge <= 0.0:
		_recharge = float(pr.get("recharge_s", 2.0))
		var m := Etat.membre(h.membre_id)
		if not m.is_empty():
			Etat.dire(pr.get("message_morsure", Langue.t("%s est blessé !")) % m["nom"])
		Etat.signaler(pr.get("evenement", "attaque_predateur"))
		Etat.blesser(h.membre_id, float(pr.get("degats", 20)), pr.get("cause", Langue.t("un fauve")))
	return true


## Vol en boucle autour du point d'origine (chauves-souris, oiseaux) : trajectoire en huit,
## déterministe, dérivée du temps de jeu et du rang de l'objet.
func _voler() -> void:
	var c: Dictionary = def["comportement"]
	var t: float = Etat.temps_jeu * float(c.get("vitesse", 1.0)) + float(index) * 1.7
	var r := float(c.get("rayon_px", 60))
	var x := _x_origine + sin(t) * r
	var h: float = lerp(float(c["hauteur_px"][0]), float(c["hauteur_px"][1]), 0.5 + 0.5 * sin(t * 2.0))
	sprite.flip_h = cos(t) < 0
	position = Vector2(round(x), round(monde.hauteur_sol(x) - h))


## Peur de l'homme : alerte à distance, fuite vers le terrier, puis cachette un moment.
## Renvoie vrai quand la peur dicte le mouvement.
func _craindre(cr: Dictionary, delta: float) -> bool:
	if cr.get("envol", false):
		return _s_envoler(cr, delta)
	if _peur == "cache":
		_cache_restant -= delta
		if _cache_restant <= 0.0 and monde.distance_humain(_x_origine) > float(cr["alerte_px"]):
			_peur = "calme"
			visible = true
		return true
	var d: float = monde.distance_humain(position.x)
	if _peur == "fuite" or d < float(cr["fuite_px"]):
		if _peur != "fuite":
			Etat.signaler("animal_effraye")
		if _peur != "fuite":
			# une fois sur deux (tirage dérivé de la graine), l'animal quitte le chemin
			# et s'enfonce dans le décor au lieu de courir devant l'homme
			_au_fond = _terrier == null and hash([Etat.graine, index, _frayeurs]) % 2 == 0
			_frayeurs += 1
			_fond_t = 0.0
		_peur = "fuite"
		if _au_fond:
			return _fuir_au_fond(cr, delta)
		if _terrier == null:
			return _fuir_au_loin(cr, d, delta)
		var dx := _x_origine - position.x
		if abs(dx) < 2.0:
			_peur = "cache"
			_cache_restant = float(cr.get("cache_s", 40.0))
			visible = false
			self.selectionne = false
			return true
		_courir(2.0)
		var x: float = position.x + sign(dx) * min(abs(dx), float(cr["vitesse_fuite_px_s"]) * delta)
		sprite.flip_h = dx < 0
		position = Vector2(x, round(monde.hauteur_sol(x)))
		return true
	sprite.speed_scale = 1.0
	if d < float(cr["alerte_px"]):
		_peur = "alerte"
		if sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")
		return true
	_peur = "calme"
	return false


## Oiseaux : à l'approche de l'homme, ils s'envolent loin de lui et disparaissent dans le ciel ;
## ils reviennent se poser plus tard, en planant, quand la place est libre.
func _s_envoler(cr: Dictionary, delta: float) -> bool:
	var plafond := float(cr.get("plafond_px", 150))
	var v := float(cr["vitesse_fuite_px_s"])
	match _peur:
		"cache":
			_cache_restant -= delta
			if _cache_restant <= 0.0 and monde.distance_humain(_x_origine) > float(cr["alerte_px"]):
				_peur = "retour"
				_alt = plafond
				_sens_envol = 1.0 if index % 2 == 0 else -1.0
				position.x = _x_origine - _sens_envol * plafond
				_vol_x = position.x
				visible = true
			return true
		"envol", "retour":
			var montee := _peur == "envol"
			if sprite.sprite_frames.has_animation("vol"):
				sprite.play("vol")
			# position exacte gardée à part : l'arrondi au pixel figerait un vol lent à haute cadence
			if _vol_x == INF:
				_vol_x = position.x
			var x: float = _vol_x + _sens_envol * v * delta
			if montee:
				_alt += v * 0.8 * delta
				if _alt >= plafond:
					_peur = "cache"
					_cache_restant = float(cr.get("cache_s", 40.0))
					visible = false
					_vol_x = INF
					return true
			else:
				# plané : descente régulière jusqu'au point d'origine
				x = move_toward(_vol_x, _x_origine, v * delta)
				_alt = plafond * clampf(abs(x - _x_origine) / plafond, 0.0, 1.0)
				if abs(x - _x_origine) < 1.0:
					_peur = "calme"
					_alt = 0.0
					_cible_errance = _x_origine
					x = _x_origine
			_vol_x = INF if _peur == "calme" else x
			sprite.flip_h = _sens_envol < 0
			position = Vector2(round(x), round(monde.hauteur_sol(x) - _alt))
			return true
	var d: float = monde.distance_humain(position.x)
	if d < float(cr["fuite_px"]):
		_peur = "envol"
		_sens_envol = -signf(monde.position_humain_proche(position.x) - position.x)
		if _sens_envol == 0.0:
			_sens_envol = 1.0
		self.selectionne = false
		Etat.signaler("oiseau_envole")
		return true
	_peur = "calme"
	return false


## Fuite vers le fond : l'animal s'éloigne en remontant vers l'arrière-plan, s'assombrit et passe
## derrière la végétation, puis disparaît. Il revient à sa place quand l'homme est loin.
func _fuir_au_fond(cr: Dictionary, delta: float) -> bool:
	var sens: float = -signf(monde.position_humain_proche(position.x) - position.x)
	if sens == 0.0:
		sens = 1.0
	_fond_t += delta
	var t := clampf(_fond_t / 1.6, 0.0, 1.0)
	var x: float = monde.borner(position.x, position.x + sens * float(cr["vitesse_fuite_px_s"]) * 0.6 * delta, false)
	_courir(2.0)
	sprite.flip_h = sens < 0
	z_index = -3   # derrière le décor
	var sombre := lerpf(1.0, 0.55, t)
	sprite.modulate = Color(sombre, sombre, sombre * 1.04)
	position = Vector2(x, round(monde.hauteur_sol(x) - 10.0 * t))
	if t >= 1.0:
		_peur = "cache"
		_cache_restant = float(cr.get("cache_s", 40.0))
		visible = false
		self.selectionne = false
		_au_fond = false
		z_index = 0
		sprite.modulate = Color.WHITE
		position = Vector2(_x_origine, round(monde.hauteur_sol(_x_origine)))
	return true


## Sans terrier, l'animal détale à l'opposé de l'humain le plus proche, puis s'apaise
## loin de lui et broute là où il s'est arrêté.
func _fuir_au_loin(cr: Dictionary, d: float, delta: float) -> bool:
	var sens: float = -signf(monde.position_humain_proche(position.x) - position.x)
	if sens == 0.0:
		sens = 1.0
	if d > float(cr["alerte_px"]) * float(cr.get("distance_fuite", 2.5)):
		_peur = "calme"
		sprite.speed_scale = 1.0
		_x_origine = position.x
		_cible_errance = position.x
		return false
	var x: float = monde.borner(position.x, position.x + sens * float(cr["vitesse_fuite_px_s"]) * delta, false)
	_courir(2.0)
	sprite.flip_h = sens < 0
	position = Vector2(x, round(monde.hauteur_sol(x)))
	return true


func _set_selectionne(v: bool) -> void:
	selectionne = v
	queue_redraw()


func _creer_lumiere(l: Dictionary) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = int(l["rayon_px"]) * 2
	tex.height = int(l["rayon_px"]) * 2
	_lumiere = PointLight2D.new()
	_lumiere.texture = tex
	_lumiere.color = Donnees.couleur(l["couleur"])
	_lumiere.energy = float(l["energie"])
	_lumiere.position = Vector2(0, -10)
	add_child(_lumiere)


func vers_dict() -> Dictionary:
	# en veille, les délais n'ont pas encore été décomptés : on sauve ce qu'il en reste vraiment
	var dort := maxf(0.0, Etat.temps_jeu - _veille_depuis) if _veille_depuis >= 0.0 else 0.0
	var rep := maxf(0.001, repousse_restante - dort) if repousse_restante > 0.0 else repousse_restante
	var v := maxf(0.001, vie - dort) if vie >= 0.0 else vie
	var d := {"usages": usages, "epuise": epuise, "repousse": rep, "vie": v, "x": position.x, "restes": restes}
	if def.has("minage"):
		d["minage_reste"] = minage_reste
	return d


func _exit_tree() -> void:
	if _terrier and is_instance_valid(_terrier):
		_terrier.queue_free()


func depuis_dict(d: Dictionary) -> void:
	usages = int(d.get("usages", 0))
	vie = float(d.get("vie", vie))
	repousse_restante = float(d.get("repousse", 0.0))
	restes = int(d.get("restes", 0))
	minage_reste = d.get("minage_reste", {})
	if def.has("minage"):
		Minage.apparence(self)
	if d.get("epuise", false):
		epuise = true
		var ae: String = def.get("epuisement", {}).get("animation_epuise", "")
		if ae != "" and sprite.sprite_frames.has_animation(ae):
			sprite.play(ae)
		else:
			visible = false
		if repousse_restante <= 0.0 and def.get("epuisement", {}).has("repousse_s"):
			repousse_restante = 0.01


## Change d'animation ; une plante qui plie au vent reste sur son image fixe.
func _jouer(anim: String) -> void:
	sprite.play(anim)
	if sprite.has_meta("souplesse"):
		sprite.stop()


## Poisson : il nage sous la surface de son étendue d'eau, d'une rive à l'autre, et fait parfois
## demi-tour (tirage dérivé de la graine et de son rang).
func _entrer_dans_l_eau(x: float) -> void:
	for e in monde.desc.get("eaux", []):
		if x >= float(e["x0"]) and x <= float(e["x1"]):
			_eau = e
	if _eau.is_empty():
		return
	# on commence là où l'eau est assez profonde (vers le milieu de l'étendue)
	var centre := (float(_eau["x0"]) + float(_eau["x1"])) / 2.0
	if _eau.get("mer", false):
		# vers le large : le bout de l'étendue où le fond est le plus bas
		var a := float(_eau["x0"]) + 40.0
		var b := float(_eau["x1"]) - 40.0
		centre = a if monde.hauteur_sol(a) > monde.hauteur_sol(b) else b
	var essais := 0
	while monde.hauteur_sol(x) - float(_eau["surface"]) < 9.0 and essais < 200:
		x = move_toward(x, centre, 2.0)
		essais += 1
	_rng.seed = hash([Etat.graine, index, x, "nage"])
	var p: Array = def["aquatique"].get("profondeur_px", [3, 8])
	var prof_max: float = monde.hauteur_sol(x) - float(_eau["surface"]) - 3.0
	_nage_y = float(_eau["surface"]) + clampf(_rng.randf_range(float(p[0]), float(p[1])), 3.0, maxf(3.0, prof_max)) + 6.0
	_nage_x = x
	_nage_sens = 1.0 if _rng.randf() < 0.5 else -1.0
	z_index = 3   # devant l'eau : on le voit nager
	position = Vector2(round(_nage_x), round(_nage_y))


func _nager(delta: float) -> void:
	var v := float(def["aquatique"].get("vitesse_px_s", 10.0))
	var x0 := float(_eau["x0"]) + 10.0
	var x1 := float(_eau["x1"]) - 10.0
	# le fond remonte près des rives : on ne nage que là où l'eau est assez profonde
	var fond: float = monde.hauteur_sol(_nage_x + _nage_sens * 8.0)
	if _nage_x + _nage_sens * 8.0 < x0 or _nage_x + _nage_sens * 8.0 > x1 or fond < _nage_y - 3.0 or _rng.randf() < delta * 0.08:
		_nage_sens = -_nage_sens
	_nage_x += _nage_sens * v * delta * (0.7 + 0.3 * sin(_t * 1.3 + float(index)))
	position = Vector2(round(_nage_x), round(_nage_y + sin(_t * 0.9 + float(index)) * 1.0))
	sprite.flip_h = _nage_sens < 0.0


## Course (fuite, charge) : l'animation « fuite » au galop si la feuille en a une,
## sinon la marche accélérée.
func _courir(acceleration: float) -> void:
	if sprite.sprite_frames.has_animation("fuite"):
		sprite.play("fuite")
		sprite.speed_scale = 1.0
	elif sprite.sprite_frames.has_animation("marche"):
		sprite.play("marche")
		sprite.speed_scale = acceleration
