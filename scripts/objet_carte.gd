extends Node2D
## Objet de la carte vue de dessus : un élément de data/objets/ posé à plat sur la carte, pied au
## sol (origine en bas au centre), trié en profondeur par sa position y. Même logique de jeu que
## l'objet de la vue de côté (verifier, agir, épuisement, repousse), lue dans les mêmes données ;
## seuls le placement et les déplacements des bêtes passent en deux dimensions.

var def: Dictionary = {}
var cle := ""                 # identifiant stable dans la carte (morceau:rang), "" si posé par le joueur
var carte: Node = null
var sprite: AnimatedSprite2D = null
var epoque_habit := "*"          # personne : époque de son habit ("*" : celle du joueur) ; à dire avant configurer()
var coupe_habit := ""            # « leger » ou « chaud » ("" : selon son dessin)
var feuille_portee := ""         # personne : feuille de son habit
var _vue := ""                # vue d'un humain de la carte : « face », « dos » ou profil
var usages := 0
var blessures := 0            # coups encaissés par une bête (data/chasse.json)
var _fuite_blessee := -1.0    # une bête touchée détale jusqu'à cet instant
var abattue := false          # tombée : sa dépouille reste au sol, à dépecer
var _butin: Dictionary = {}   # ce que donnera la dépouille (l'arme qui l'a tuée compte)
var confiance := 0             # bouchées acceptées de la main du joueur (scripts/elevage.gd)
var mache := 0.0               # elle mange ce qu'on lui a tendu, sans bouger
var _carcasse_s := 0.0        # temps avant que les charognards ne l'emportent
var epuise := false
var repousse_restante := 0.0
var restes := 0
var entaille_a := -1.0         # arbre à résine entaillé : instant où il en redonnera (-1 : jamais entaillé)
var _marque: AnimatedSprite2D = null   # l'entaille dessinée sur le tronc
var _symbole: Node2D = null            # ce que donnera le prochain geste, devant l'arbre visé
var vie := -1.0
var eteint := false           # foyer sans feu : il reste en place et se rallume (« fin_de_vie.eteint »)
var selectionne := false : set = _set_selectionne
var tour := 0.0               # en 3D, de combien le bâtiment est tourné autour de son seuil (radians)
var devant_3d := 0.0          # en 3D, jusqu'où avance sa façade
var ecart_3d := Vector2.ZERO  # en 3D, le pas de côté d'une pierre ou d'un buisson que gênait un tronc
var rayon_3d := 0.0           # en 3D, rayon du contour vrai de son modèle (scripts/vue3d/formes_3d.gd) ; 0 : aucun
var rayon_solide := 0.0       # rayon de l'emprise au sol qui bloque le passage (0 : aucune)
var invisible := false        # eau où l'on boit : pas de dessin
var _origine := Vector2.ZERO
var _cible := Vector2.ZERO
var _pause := 0.0
var _peur := "calme"
var _cache := 0.0
var _rng := RandomNumberGenerator.new()
var _lumiere: PointLight2D = null
var _clarte: Sprite2D = null     # lumière qui entre par une brèche (data « clarte »)
var _largeur := 16.0
var index := 0                # pour la géologie (scripts/minage.gd)
var gisement: Dictionary = {}
var minage_reste: Dictionary = {}
var suivi: Dictionary = {}      # ses bêtes : poulains de l'écurie, attelage de la charrette (scripts/ecuries.gd)
var chantier: Dictionary = {}   # plan fantôme du camp : {"recette", "depose": {ressource: n}, "pris", "ancien"}
var pont: Array = []            # pont fini : ses deux bouts [ax, ay, bx, by] (scripts/pont.gd)
var _tablier: Pont = null
var piece := -1                 # habitation : rang de sa pièce (scripts/interieurs.gd), -1 tant qu'on n'y est pas entré
var traits: Dictionary = {}     # flèches plantées dans la bête, à reprendre en la dépeçant : {ressource: nombre}
var contenu: Dictionary = {}    # ballot posé à terre : {ressource: nombre}
var garde: Dictionary = {}      # l'âge de ses aliments (scripts/conservation.gd)
var _depose_vu: Dictionary = {}  # dépôt déjà dessiné sur le plan
var _montage: Tween = null      # pièces d'une poignée en train de se poser
var _plan: Sprite2D = null      # dessin du plan fantôme (camp.texture_plan)


func configurer(d: Dictionary, c: String, pos: Vector2, k: Node) -> void:
	def = d
	cle = c
	carte = k
	position = pos.round()
	_origine = position
	_cible = position
	_rng.seed = hash([Etat.graine, "objet", c, d.get("id", "")])
	if def.has("sprite") and not invisible:
		var decl: Dictionary = def["sprite"]
		if decl.has("variantes"):
			# plusieurs feuilles possibles (entrées de grotte…) : la graine choisit
			decl = decl.duplicate()
			var vs: Array = decl["variantes"]
			# les maisons d'une même ville diffèrent ; de même tout ce qui est posé sans numéro d'ordre
			# (silex autour du départ, critique du 24/12 : tous avaient le même dessin)
			if decl.get("variante_selon_place", false) or c == "":
				decl["feuille"] = vs[absi(hash([Etat.graine, "variante", Vector2i(position)])) % vs.size()]
			else:
				decl["feuille"] = vs[_rng.randi_range(0, vs.size() - 1)]
		# un bâtiment monté pièce par pièce reste, une fois fini, celui qu'on a vu se monter
		var monte := c == "" and Donnees.chantiers.has(str(def.get("id", "")))
		if monte:
			decl = decl.duplicate()
			decl["feuille"] = Donnees.chantiers[def["id"]]["dessin"]
		# les gens de rencontre (nomades, voisins, marchands) portent l'habit de leur époque
		var gens := TenuesEpoque.est_une_personne(str(decl.get("feuille", "")))
		if gens:
			var ep: String = TenuesEpoque.actuelle() if epoque_habit == "*" else epoque_habit
			decl = TenuesEpoque.habiller(decl, ep, coupe_habit if coupe_habit != "" else TenuesEpoque.coupe_de(decl["feuille"]))
			sprite = FabriqueSprites.creer(decl, true)
			sprite.material = Apparence.materiau(-1, {}, ep, hash([Etat.graine, c, position]))
			feuille_portee = decl["feuille"]
		else:
			sprite = FabriqueSprites.creer(decl, true)
		_offset_sol = sprite.offset.y
		_largeur = float(def["sprite"]["cadre"][0])
		add_child(sprite)
		# les variantes d'une même espèce se tournent au hasard, pour la diversité
		if not monte and (def.has("comportement") or _rng.randf() < 0.5):
			sprite.flip_h = _rng.randf() < 0.5
		_desynchroniser()
		# décor figé (demande d'Axel du 18/12 : arbres, buissons et plantes ne bougent plus ; le jeu
		# rame moins sur téléphone) : data/carte/generation.json « decor_fige »
		var fige: Dictionary = Donnees.carte.get("decor_fige", {})
		if not def.has("comportement") and str(def.get("categorie", "")) in fige.get("categories", []):
			_fige = true
			sprite.animation_changed.connect(_figer.call_deferred)
			_figer()
	var solides: Dictionary = Donnees.carte.get("peuplement", {}).get("solides", {})
	for cle_s in [def.get("categorie", ""), def.get("id", "")]:
		if solides.has(cle_s):
			rayon_solide = _largeur * float(solides[cle_s])
	index = hash(c) & 0xffffff
	if def.has("minage") and sprite:
		Minage.preparer(self)
		if not (gisement.get("apparait_si", {}) as Dictionary).is_empty():
			# la veine se montre dès que le savoir est acquis, même sur une roche déjà à l'écran
			Technologies.technologie_maitrisee.connect(func(_id): Minage.apparence(self))
	if def.has("duree_vie_s"):
		vie = float(def["duree_vie_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if def.has("lumiere"):
		_creer_lumiere(def["lumiere"])
	if def.has("clarte") and sprite:
		# rien que de la lumière : le dessin déclaré ne sert qu'à la carte dévoilée
		sprite.visible = false
		_clarte = preload("res://scripts/clarte.gd").new()
		_clarte.preparer(def["clarte"], position, carte)
		add_child(_clarte)
	if (def.has("flammes") or def.has("sprite_devant")) and sprite:
		_poser_flammes()
	if def.has("aquatique") and sprite:
		# poisson vu à travers l'eau : plus pâle, teinté de l'eau, sans ombre au sol
		var teinte := Donnees.couleur("eau_2").lerp(Color.WHITE, 0.4)
		teinte.a = float(Donnees.carte.get("poissons", {}).get("opacite", 0.7))
		sprite.modulate = teinte
		z_index = Pont.Z - 1      # il passe sous les ponts
	maj_saison()
	if a_plat():
		z_index = int(Donnees.carte["a_plat"]["z"])
	if def.get("plan", "") == "sol":
		z_index = -4        # posé à plat (voie pavée) : on marche dessus, sous les personnages
	if def.has("z"):
		z_index = int(def["z"])
	if def.has("visible_si"):
		Technologies.progression_changee.connect(_maj_visible_si)
		_maj_visible_si()
	_revoir_traitement()
	queue_redraw()


## Jusqu'où va son pied, à plat ou en 3D.
func emprise() -> float:
	return maxf(rayon_solide, rayon_3d) if rayon_3d > 0.0 and carte != null and carte.en_3d() else rayon_solide


## Le point p vu de ce bâtiment comme s'il n'était pas tourné : x le long de sa façade, y devant elle.
func vu_de_face(p: Vector2) -> Vector2:
	return (p - position).rotated(-angle_3d())


func angle_3d() -> float:
	return tour if tour != 0.0 and carte != null and carte.en_3d() else 0.0


## De son milieu à sa façade, où l'on se tient pour entrer.
func devant() -> float:
	return devant_3d + 5.0 if devant_3d > 0.0 and carte != null and carte.en_3d() else rayon_solide / 2.0


## Bas et posé au sol : on marche dessus, il ne passe jamais devant un personnage ni une bête
## (data/carte/generation.json « a_plat »).
func a_plat() -> bool:
	var c: Dictionary = Donnees.carte.get("a_plat", {})
	if c.is_empty() or sprite == null or rayon_solide > 0.0 or def.has("comportement") or def.has("aquatique"):
		return false
	var noms := [str(def.get("id", "")), str(def.get("categorie", ""))]
	if noms.any(func(n): return n in c.get("sauf", [])):
		return false
	if noms.any(func(n): return n in c.get("toujours", [])):
		return true
	var e: Array = Donnees.emprises.get(noms[0], [])
	var haut := -float(e[1]) if not e.is_empty() else float(def["sprite"]["cadre"][1])
	return haut <= float(c.get("hauteur_max", 0.0))


## Objet qui n'existe pas encore à l'époque du joueur (« visible_si » : technologie, états) : les
## caravanes de marchands ne parcourent la carte qu'une fois le bronze maîtrisé. La place est
## tirée de la graine dès le début ; l'objet paraît quand le savoir est là.
func _maj_visible_si() -> void:
	var c: Dictionary = def["visible_si"]
	var v: bool = Technologies.etat(str(c.get("technologie", ""))) in c.get("etats", ["maitrisee"])
	if v and not visible and Gisements.est(def) and usages == 0 and Gisements.couvert(carte, self):
		v = false      # on a bâti dessus sans savoir : le minerai reste sous la maison
	if v != visible and not epuise:
		visible = v
		if not v:
			self.selectionne = false


## Seuls les objets qui changent d'eux-mêmes (bêtes, feu qui s'éteint, plante qui repousse, grand
## élément qui peut cacher le personnage) sont traités à chaque image.
func _revoir_traitement() -> void:
	set_process(def.has("comportement") or def.has("aquatique") or vie > 0.0 or repousse_restante > 0.0 or _surveille \
		or _brule > 0.0 or entaille_a > Etat.temps_jeu or (_lumiere != null and (_lueur > 0.0 or def["lumiere"].get("selon_jour", false))))


var _surveille := false          # le personnage est tout près : peut-être caché derrière


## Appelé par le personnage dirigé pour les éléments qui l'entourent : seuls ceux-là regardent s'ils
## le cachent, tous les autres arbres dorment.
func surveiller_personnage() -> void:
	if not _surveille and sprite != null and (_peut_cacher() or _cache_le_but()):
		_surveille = true
		_revoir_traitement()


## Est-il devant ce que montre la flèche du guide ?
func _cache_le_but() -> bool:
	var b = carte.a_voir      # sans type : l'objet montré a pu quitter la carte entre-temps
	if not is_instance_valid(b) or b == self or b.position.y >= position.y - 2 or z_index < 0 or def.get("plan", "") == "sol":
		return false
	# même un rondin, trop bas pour cacher quelqu'un, cachait la branche derrière lui (critique du 23/12)
	var r := rect_clic()
	var points := [b.position - Vector2(0, 5), b.position - Vector2(0, 14)]
	if def.has("camp"):      # le cadre d'un bâtiment déborde sur l'herbe : seul son dessin cache
		return points.any(func(p): return FabriqueSprites.peint(sprite, p, 3.0))
	return points.any(func(p): return r.has_point(p))


## Assez grand pour cacher le personnage (data/carte/generation.json « translucide »).
func _peut_cacher() -> bool:
	# une bête reste bien visible : c'est elle qu'on regarde
	return not def.has("comportement") and _largeur > float(Donnees.carte.get("translucide", {}).get("largeur_min", 40.0)) and def.get("plan", "") != "sol" \
		and z_index >= 0      # ce qui est à plat sous les pieds ne cache personne


## Un bâtiment, un foyer ou un champ : jamais d'ombre au sol (Axel, 24/12 : « Retire l'ombre des bâtiments »).
func est_bati() -> bool:
	return has_meta("assise") or def.has("camp") or str(def.get("categorie", "")) in ["habitat", "camp", "champ"]


func est_interactif() -> bool:
	if def.has("visible_si") and not visible:
		return false
	if Defrichage.vise(self):
		return true      # bâton à fouir en main : même l'herbe et le décor se dégagent
	if epuise and not def.has("galerie"):
		return restes > 0
	if abattue:
		return true
	if def.get("plan", "") != "jeu" or not def.has("action") or _peur == "cache" or _peur == "envol":
		return false
	if not en_saison() and not sans_fruits():
		return false
	var p: String = def.get("periode", "")
	return p == "" or (p == "nuit") == Etat.est_nuit()


func en_saison() -> bool:
	return not def.has("saisons_recolte") or Etat.saison().get("id", "") in def["saisons_recolte"]


## Buisson à baies hors de sa saison : on le prend quand même, pour ses branches (bloc « epuisement.restes »),
## et il disparaît comme les autres (demande d'Axel, 23/12 : « même les buissons qui ont pas de baie »).
func sans_fruits() -> bool:
	return not epuise and visible and not en_saison() and def.get("epuisement", {}).has("restes") and not Repousse.regle(def).is_empty()


## Ce que l'on tire de cet objet dans l'état où il est (avant outils et coups répétés).
func donne() -> Dictionary:
	if epuise or sans_fruits():
		return def.get("epuisement", {}).get("restes", {}).get("ressource", {})
	return def.get("ressource", {})


## Pourquoi cet objet, qui sert d'habitude, ne donne rien en ce moment (« » si c'est un simple décor
## ou s'il peut servir) : déjà cueilli, vidé, hors saison.
func pourquoi_rien() -> String:
	if not visible or est_interactif() or def.get("plan", "") != "jeu" or not def.has("action"):
		return ""
	var mots: Dictionary = Donnees.toucher.get("refus", {})
	if def.has("saisons_recolte") and not (Etat.saison().get("id", "") in def["saisons_recolte"]):
		var liste: Array = Donnees.saisons.get("saisons", [])
		var i := liste.find(Etat.saison())
		for k in range(1, liste.size()):
			var s: Dictionary = liste[(i + k) % liste.size()]
			if s["id"] in def["saisons_recolte"]:
				return str(mots.get("saison", "%s")) % str(s.get("quand", ""))
		return ""
	if epuise:
		return str(mots.get("cueilli" if repousse_restante > 0.0 else "vide", ""))
	return ""


func portee() -> float:
	if Elevage.nourrissable(self):
		return float(Elevage.conf("apprivoiser")["portee_px"])
	var p := float(def.get("portee_action_px", 0))
	# une bête se vise de plus loin qu'on ne la frappe : le personnage s'en approche lui-même
	return Chasse.portee_visee(self) if Chasse.a_traquer(self) else p


## Se montre au joueur, ou n'est plus qu'une souche que le bâton à fouir arrache.
func offert() -> bool:
	return visible or Defrichage.vise(self)


## Rectangle touchable (coordonnées du monde).
func rect_clic() -> Rect2:
	if not _pieces.is_empty():
		return Rect2(position + _zone_peinte.position, _zone_peinte.size).grow(1.0)
	if _clarte != null:
		return Rect2(position + _clarte.zone.position, _clarte.zone.size)
	if _plan != null:
		var tp := _plan.texture.get_size()
		return Rect2(position.x - tp.x / 2 - 3, position.y - tp.y - 3, tp.x + 6, tp.y + 6)
	if _tablier != null:
		# en chantier, son « ? » et sa bulle se tiennent à la rive d'où l'on bâtit
		return _tablier.cadre() if chantier.is_empty() else Rect2(position - Vector2(14, 16), Vector2(28, 22))
	if sprite == null:
		return Rect2(position - Vector2(8, 8), Vector2(16, 16))
	var t := FabriqueSprites.taille(def["sprite"])
	if abattue:
		return Rect2(position.x - t.y / 2 - 4, position.y - t.x * 0.8 - 2, t.y + 8, t.x * 0.8 + 8)
	return Rect2(position.x - t.x / 2 - 3, position.y - t.y - 3, t.x + 6, t.y + 6)


## Ce point est-il sur lui ? Un pont se touche tout du long, mais pas à côté.
func sous(p: Vector2) -> bool:
	return _tablier.contient(p, 3.0) if _tablier != null else rect_clic().has_point(p)


## Jusqu'où son dessin (debout ou couché) peut s'étendre depuis ses pieds, marges du toucher comprises.
var _portee_dessin := -1.0
func portee_dessin() -> float:
	if _clarte != null or _plan != null or _tablier != null or not def.has("sprite"):
		return INF
	if _portee_dessin < 0.0:
		var t := FabriqueSprites.taille(def["sprite"])
		_portee_dessin = maxf(Vector2(t.x / 2.0, t.y).length(), Vector2(t.y / 2.0, t.x).length()) + 16.0
	return _portee_dessin


const PETIT := 28.0              # en dessous, tout le cadre se touche (confort du doigt)


## Élément rendu translucide (ou en train de le devenir) parce qu'il cache le personnage.
func translucide() -> bool:
	return sprite != null and sprite.modulate.a < 0.95 and _peut_cacher() and not def.has("aquatique")


## Ce que vaut un toucher au point p : 0 rien, 1 tout près du dessin, 2 en plein dessus. Un élément
## translucide se touche encore, mais après tout ce qu'on voit à travers lui (Carte.objet_sous).
func toucher_en(p: Vector2) -> int:
	if Defrichage.souche(self):
		return 2 if Rect2(position - Vector2(12, 16), Vector2(24, 22)).has_point(p) else 0
	if not sous(p):
		return 0
	if _plan != null or sprite == null or not sprite.visible or abattue:
		return 2
	var t := FabriqueSprites.taille(def["sprite"])
	if FabriqueSprites.peint(sprite, p):
		return 2
	if maxf(t.x, t.y) <= PETIT:
		return 1
	return 1 if FabriqueSprites.peint(sprite, p, 3.0) else 0


## meneur : le personnage que dirige le joueur, qui doit tenir l'outil EN MAIN (règle d'Axel du
## 20/12) ; un villageois qui travaille seul se sert des outils de la barre.
func verifier(meneur := true) -> Dictionary:
	if meneur and Defrichage.vise(self):
		return Defrichage.verifier(self)
	# un villageois compte sur la réserve du camp, le meneur sur son sac (Etat.portee_stock)
	var avant := Etat.portee_stock
	Etat.portee_stock = "" if meneur else "tribu"
	var v := _verifier(meneur)
	# le gibier abattu par le joueur ne se refuse pas : ce qui pèse trop reste sur place en ballot
	if v["ok"] and not (meneur and def.has("chasse")) and not Etat.peut_porter(_gain_attendu(meneur)):
		v = {"ok": false, "trop_lourd": true, "raison": str(Etat.portage().get("message_plein" if meneur else "message_reserve_pleine", ""))}
	Etat.portee_stock = avant
	return v


## Ce que rapporterait un geste, pour savoir si on peut le porter.
func _gain_attendu(meneur := true) -> Dictionary:
	if epuise:
		return donne() if not def.has("galerie") else {}
	if entaillable(meneur):
		return def["entaille"].get("ressource", {})
	if def.has("minage"):
		return {"pierre": 1}
	return _recolte() if def.has("ressource") else {}


func _verifier(meneur: bool) -> Dictionary:
	if _brule > 0.0:
		return {"ok": false, "raison": str(_incendie.get("message_pres", ""))}
	if epuise:
		return {"ok": restes > 0 or def.has("galerie"), "raison": ""}
	if abattue:
		return {"ok": true, "raison": ""}
	if meneur and Elevage.nourrissable(self):
		return Elevage.verifier(self)
	if carte.canaux.assoiffe(self):
		return {"ok": false, "raison": str(Canaux.reglages()["textes"]["assoiffe"])}
	if carte.cite != null and carte.cite.courant != null and carte.cite.courant.coupe(self):
		return {"ok": false, "raison": str(Donnees.courant["textes"]["a_sec" if carte.cite.courant.a_sec(self) else "coupe"])}
	if def.get("action", "") == "effrayer" and not Chasse.a_traquer(self, meneur):
		return {"ok": true, "raison": ""}      # sans arme assez forte, on crie : toujours possible
	if def.get("action", "") == "reprendre":
		for id in contenu:
			if Etat.au_camp or Etat.place_au_sac(id) > 0:
				return {"ok": true, "raison": ""}
		return {"ok": false, "trop_lourd": true, "raison": str(Etat.portage().get("message_plein", ""))}
	if def.get("action", "") == "batir":
		if chantier.is_empty() or carte == null or carte.camp == null:
			return {"ok": false, "raison": ""}
		if not carte.camp.deposable(self):
			return {"ok": false, "raison": Langue.t("Il manque : ") + Donnees.texte_cout(carte.camp.manque(self))}
		return {"ok": true, "raison": ""}
	if _camp().has("transformations"):
		return _verifier_poste(meneur)
	if meneur and Etat.creatif and Creatif.outil_pour(self) != "":
		return {"ok": true, "raison": ""}      # l'outil viendra dans sa main au moment du geste
	# le savoir d'abord : des graviers de torrent ne se lavent qu'une fois qu'on sait ce qu'on y cherche
	var req: Dictionary = def.get("requiert", {})
	if req.has("debloque") and not Technologies.est_debloque(req["debloque"]):
		return {"ok": false, "raison": Technologies.a_apprendre(req)}
	if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req["etats"]):
		return {"ok": false, "raison": Technologies.a_apprendre(req)}
	if def.has("minage"):
		var vm := Minage.verifier(self, meneur)
		if not vm["ok"]:
			return vm
	# l'outil exigé doit être EN MAIN (règle d'Axel du 20/12), pas seulement dans la barre
	if req.has("outil") and not Etat.outil_pret(str(def.get("action", "")), str(req["outil"]), meneur):
		var ou := Etat.ou_est_outil(str(def.get("action", "")), str(req["outil"]))
		if ou != "":
			return Etat.outil_pas_en_main(ou)
		return {"ok": false, "raison": req.get("message_outil", Langue.t("Il manque un outil."))}
	if def.has("chasse"):
		return Chasse.verifier(self, meneur)
	var geste: String = def.get("action", "")
	var go: Dictionary = Donnees.inventaire.get("gestes_outilles", {}).get(geste, {})
	if not go.is_empty() and not def.has("minage") and not Etat.outil_pret(geste, "", meneur):
		var ou_g := Etat.ou_est_outil(geste)
		if ou_g != "":
			return Etat.outil_pas_en_main(ou_g)
		return {"ok": false, "raison": go.get("message", Langue.t("Il manque un outil."))}
	var cout := cout_action()
	if not Etat.possede(cout):
		return {"ok": false, "raison": Langue.t("Il manque : ") + Etat.manquants(cout)}
	return {"ok": true, "raison": ""}


## Bloc « camp » de l'objet (bâtiment du campement), ou {}.
func _camp() -> Dictionary:
	var c = def.get("camp")
	return c if c is Dictionary else {}


## Poste de travail du camp (foyer, séchoir, four…) : la saison convient et une transformation est
## possible avec le stock.
func _verifier_poste(meneur := true) -> Dictionary:
	var c: Dictionary = def["camp"]
	if c.has("saisons") and not (Etat.saison().get("id", "") in c["saisons"]):
		return {"ok": false, "raison": Langue.t("Pas en cette saison.")}
	var connues := _transformations_connues()
	if connues.is_empty() and def["camp"].has("sans_savoir"):
		return {"ok": true, "raison": ""}
	if not connues.is_empty() and def["camp"].get("choix", false):
		return {"ok": true, "raison": ""}      # marchands : la fenêtre d'échange montre ce qui manque
	var manque := {}
	var outil := ""
	for t in connues:
		if _peut_faire(t) and (meneur or not _de_trop(t)):
			return {"ok": true, "raison": ""}
		if outil == "":
			outil = Etat.outil_recette_manquant(t)
		if manque.is_empty():
			manque = t.get("entree", {})
	if meneur and _recettes_ici().any(func(t): return Etat.possede(t["entree"])):
		return {"ok": true, "raison": ""}      # une hache à couler au four, choisie dans la fenêtre
	return {"ok": false, "raison": outil if outil != "" else Langue.t("Il manque : ") + Etat.manquants(manque)}


## A-t-on de quoi faire cette transformation : ce qui entre, et l'outil qu'elle demande (« requiert.outil » :
## le racloir du tanneur) ? Un villageois à son poste se sert aussi de celui que le meneur a au sac.
func _peut_faire(t: Dictionary) -> bool:
	return Etat.possede(t.get("entree", {})) and (Etat.outil_recette_manquant(t) == ""
		or not def["camp"].get("choix", false) and Etat.tout_le_stock().has(str(t["requiert"]["outil"])))


## Transformations du poste que la tribu sait faire : une transformation qui porte « requiert »
## (technologie, états) attend ce savoir (l'alliage du bronze au four de fondeur, par exemple).
## Un poste « sans_savoir » qui nomme son savoir (« technologie » : le commerce, chez les marchands) n'en
## connaît aucune avant lui : une seule offre permise plus tôt cachait la rencontre, et le savoir avec.
func _transformations_connues() -> Array:
	var res := []
	var savoir := str(def["camp"].get("sans_savoir", {}).get("technologie", ""))
	if savoir != "" and Technologies.etat(savoir) != "maitrisee":
		return res
	for t in def["camp"]["transformations"]:
		var req: Dictionary = t.get("requiert", {})
		if req.has("technologie") and not (Technologies.etat(req["technologie"]) in req.get("etats", ["maitrisee"])):
			continue
		if def["camp"].get("choix", false) and Etat.outil_recette_manquant(t) != "":
			continue      # le prix juste d'un marchand ne se propose qu'à qui a sa balance
		res.append(t)
	return res


## Un geste au poste : la première transformation possible (entrée du stock -> sortie au stock).
## Un poste dont on ne connaît encore aucune transformation mais qui déclare « sans_savoir »
## (les marchands croisés avant de savoir commercer) dit son message et émet son événement.
func _travailler(acteur_id := -1) -> void:
	var connues := _transformations_connues()
	var ss: Dictionary = def["camp"].get("sans_savoir", {})
	if connues.is_empty() and not ss.is_empty():
		Etat.dire(str(ss.get("message", "")))
		if ss.has("evenement"):
			Etat.signaler(ss["evenement"])
		return
	# marchands (« choix ») : le joueur choisit son échange dans une fenêtre (Hud.ouvrir_echange)
	if def["camp"].get("choix", false) and carte and carte.heros and "partie" in carte.heros \
			and carte.heros.partie and carte.heros.partie.hud and carte.heros.get("distant") != true and acteur_id == carte.heros.membre_id:
		carte.heros.partie.hud.ouvrir_echange(self)
		return
	# un villageois ne dépense pas l'or de la tribu chez les marchands
	var gardes: Array = Donnees.commerce.get("reserves_au_joueur", []) if def["camp"].get("choix", false) else []
	var possibles := connues.filter(func(t): return _peut_faire(t) and not _de_trop(t) \
			and not t.get("entree", {}).keys().any(func(r): return r in gardes))
	for t in possibles:
		if not _en_a_assez(t):
			transformer(t)
			return
	if not possibles.is_empty():
		transformer(possibles[0])


## Le camp a-t-il déjà « assez » de tout ce que sort cette transformation ? Le poste passe alors à la suivante.
func _en_a_assez(t: Dictionary) -> bool:
	if not t.has("assez"):
		return false
	for id in t.get("sortie", {}):
		if Etat.disponible(str(id)) < int(t["assez"]):
			return false
	return true


## Une réserve que les villageois ne dépassent pas (« sans_exces » : le charbon de bois, qui viderait sinon la
## réserve de bois). Le joueur, lui, en fait tant qu'il veut dans la fenêtre du four.
func _de_trop(t: Dictionary) -> bool:
	return t.get("sans_exces", false) and _en_a_assez(t)


## Bâtiment de production ou de transformation que le joueur fait marcher dans sa fenêtre
## (Hud.ouvrir_poste) : poste du camp qui n'est pas un marchand et dont on connaît un savoir-faire.
func est_poste() -> bool:
	var c := _camp()
	if c.get("choix", false):
		return false
	return c.has("transformations") and not _transformations_connues().is_empty() or not _recettes_ici().is_empty()


## Les recettes que l'on sait faire et qui se font ici (feu, four de fondeur…), en savoir-faire de poste.
## Un feu éteint n'en fait aucune. Les villageois n'en font pas d'eux-mêmes : le joueur les choisit.
func _recettes_ici() -> Array:
	if eteint or epuise or not chantier.is_empty():
		return []
	return Donnees.recettes_du_lieu(def).filter(func(r): return Etat.savoir_atteint(r)).map(Donnees.en_transformation)


## Geste propre d'un feu (le nourrir, s'y réchauffer), qui garde son bouton dans la fenêtre.
func geste_propre() -> bool:
	return not _camp().has("transformations") and def.has("action")


## Un geste au poste avec la transformation t choisie (entrée du stock -> sortie au stock).
func transformer(t: Dictionary) -> bool:
	if t.has("recette"):
		return carte.heros.partie.faire_au_lieu(self, str(t["recette"]))
	if not (t in _transformations_connues()) or not _peut_faire(t):
		return false
	Etat.retirer(t.get("entree", {}))
	Etat.ajouter(t.get("sortie", {}))
	_prevenir_hote("transformer", t)
	Etat.dire("+ " + Donnees.texte_cout(t.get("sortie", {})))
	Etat.essayer("fait:travailler")
	if t.has("evenement"):
		Etat.signaler(t["evenement"])
	return true


## Les offres que l'on sait faire à ce poste (marchands : ce qu'on peut échanger).
func offres() -> Array:
	var c := _camp()
	return (_transformations_connues() if c.has("transformations") else []) + ([] if c.get("choix", false) else _recettes_ici())


## Un échange choisi dans la fenêtre : l'offre t (entrée -> sortie), si le stock le permet.
func echanger(t: Dictionary) -> bool:
	if not (t in _transformations_connues()) or not _peut_faire(t):
		return false
	Etat.retirer(t.get("entree", {}))
	Etat.ajouter(t.get("sortie", {}))
	_prevenir_hote("echanger", t)
	Etat.dire("+ " + Donnees.texte_cout(t.get("sortie", {})))
	Etat.essayer("fait:echanger")
	if t.has("evenement"):
		Etat.signaler(t["evenement"])
	if t.has("decouvre"):
		Etat.signaler(t["decouvre"])
	return true


## Chez un invité, l'hôte refait ce geste avec son sac (scripts/ensemble.gd).
func _prevenir_hote(geste: String, t: Dictionary) -> void:
	if Etat.invite:
		Etat.pour_hote.emit(geste, [carte.reference(self), def["camp"]["transformations"].find(t)], true)


func duree_usage(meneur := true) -> float:
	if meneur and est_habitation():
		return 0.0
	if meneur and Defrichage.vise(self):
		return Defrichage.duree(self)
	if epuise and restes > 0:
		return float(def.get("epuisement", {}).get("restes", {}).get("duree_usage", 1.0))
	if eteint:
		return float(_si_eteint().get("duree_usage", def.get("duree_usage", 1.0)))
	if abattue:
		return float(Chasse.taille(def).get("depecage_s", 2.0))
	if meneur and Elevage.nourrissable(self):
		return float(Elevage.conf("apprivoiser")["duree_s"])
	var f: float = Etat.effet_outils(str(def.get("action", "")), false, str(def.get("categorie", "")))["duree"]
	if entaillable(meneur):
		return float(def["entaille"].get("duree_usage", 1.5)) * f
	if Repousse.d_un_coup(def):
		f *= 1.0 + float(Donnees.repousse.get("part_geste", 0.0)) * (_cueillettes() - 1)
	return float(def.get("duree_usage", 1.0)) * (Minage.facteur_duree(def) if def.has("minage") else 1.0) * f * carte.canaux.facteur_duree(self) \
		* (carte.cite.vapeur.facteur_duree(self) if carte.cite != null and carte.cite.vapeur != null else 1.0)


func _recolte() -> Dictionary:
	if abattue:
		return _butin
	if sans_fruits():
		return donne().duplicate()
	var fruits: Dictionary = def.get("ressource", def.get("chasse", {}).get("butin", {}))
	var ef: Dictionary = Etat.effet_outils("chasser" if def.has("chasse") else str(def.get("action", "")), def.get("gros", false), str(def.get("categorie", "")))
	var r := {}
	for id in fruits:
		r[id] = int(ceil(int(fruits[id]) * float(ef["rendement"]) - 0.001))
	if not fruits.is_empty():
		for id in ef["bonus"]:
			r[id] = int(r.get(id, 0)) + int(ef["bonus"][id])
	return r


## Combien de cueillettes prend ce geste : toutes celles qui restent (scripts/repousse.gd), dans la limite
## de ce que l'on peut porter ; ce qui ne tient pas reste sur la plante.
func _d_un_coup(donne: Dictionary) -> int:
	if not Repousse.d_un_coup(def):
		return 1
	var fois := _cueillettes()
	while fois > 1 and not Etat.peut_porter(_multiplier(donne, fois)):
		fois -= 1
	return fois


func _cueillettes() -> int:
	if sans_fruits():
		return 1
	return maxi(1, int(def.get("epuisement", {}).get("apres_usages", 1)) - usages)


static func _multiplier(q: Dictionary, n: int) -> Dictionary:
	var r := {}
	for id in q:
		r[id] = int(q[id]) * n
	return r


func agir(acteur_id: int) -> void:
	# un villageois se sert d'un outil de la barre, le meneur de celui qu'il tient
	var meneur: bool = carte == null or carte.heros == null or not ("membre_id" in carte.heros) \
		or carte.heros.membre_id == acteur_id
	if not est_interactif() or not verifier(meneur)["ok"]:
		return
	var avant := Etat.portee_stock
	Etat.portee_stock = "" if meneur else "tribu"
	_agir(acteur_id, meneur)
	Etat.portee_stock = avant


## Zone de stockage du camp (bloc « camp.stockage ») : elle s'ouvre au toucher (Hud.ouvrir_reserve).
func est_depot() -> bool:
	return _camp().has("stockage")


## Râtelier : combien d'outils y tiennent (bloc « camp.outils »), 0 si ce n'en est pas un.
func crochets() -> int:
	return int(_camp().get("outils", 0))


func outils_pendus() -> int:
	return contenu.values().reduce(func(a, b): return a + b, 0)


var _pendus: Array = []

## Montre les outils pendus au râtelier (« camp.colonnes_x », « camp.rangs_y ») : deux courts l'un sous
## l'autre dans une colonne, ou deux longs (lance, arc…) côte à côte.
func maj_ratelier() -> void:
	if crochets() <= 0:
		return
	for s in _pendus:
		s.queue_free()
	_pendus.clear()
	var xs: Array = _camp()["colonnes_x"]
	var ys: Array = _camp()["rangs_y"]
	var courts := []
	var longs := []
	for id in contenu:
		var t := Donnees.texture("sprites/interieurs/pendus/%s.png" % id)
		if t != null:
			for i in int(contenu[id]):
				(longs if t.get_height() > float(ys[1]) - float(ys[0]) else courts).append(t)
	var colonne := 0
	for lot in [courts, longs]:
		for i in range(0, lot.size(), 2):
			var paire: Array = lot.slice(i, i + 2)
			for j in paire.size():
				if colonne >= xs.size():
					return
				var t: Texture2D = paire[j]
				var s := Sprite2D.new()
				s.texture = t
				s.centered = false
				var ecart: float = 0.0 if lot == courts or paire.size() == 1 else (-0.5 if j == 0 else 0.5) * (paire[0].get_width() + paire[1].get_width() + 1.0) / 2.0
				s.position = Vector2(float(xs[colonne]) + ecart - t.get_width() / 2.0, float(ys[j if lot == courts else 0])).round()
				add_child(s)
				_pendus.append(s)
			colonne += 1


## Une habitation de la tribu, où l'on entre (data/carte/interieurs.json).
func est_habitation() -> bool:
	if carte == null or carte.get("interieurs") == null or au_poste or not chantier.is_empty():
		return false
	var id := str(def.get("id", ""))
	return (def.get("action", "") == "entrer" and Donnees.interieurs.get("batiments", {}).has(id) or carte.interieurs.etages.vaut(id)) and carte.places.has(self)


## Il est à l'intérieur, à l'endroit où l'on s'en sert : le toucher ne fait plus entrer (scripts/partie_carte.gd « passer »).
var au_poste := false
var poste_en := Vector2.INF             # où il se tourne pour s'en servir


## Ce par quoi on passe d'un lieu à un autre : grotte, habitation, sortie.
func est_entree() -> bool:
	return def.has("passage") or est_habitation()


## Le ballot rend ce que le sac peut reprendre ; vide, il disparaît.
func _reprendre_ballot() -> void:
	var pris := {}
	for id in contenu.keys():
		var n := int(contenu[id])
		var k := n if Etat.au_camp else mini(n, Etat.place_au_sac(id))
		if k > 0:
			Conservation.accorder(garde, contenu, id)
			Etat.ajouter({id: k}, garde)
			pris[id] = k
			contenu[id] = n - k
			Conservation.accorder(garde, contenu, id)
			if n == k:
				contenu.erase(id)
	Etat.dire("+ " + Donnees.texte_cout(pris))
	if contenu.is_empty():
		carte.retirer_objet(self)


## Arbre à résine (bloc « entaille ») : le premier geste du meneur, outil tranchant en main, entaille
## l'écorce et donne de la résine sans abattre l'arbre ; le suivant l'abat, tant que la sève n'est pas
## revenue (« recharge_s »). Un villageois au bois abat, il n'entaille pas.
func entaillable(meneur := true) -> bool:
	if not meneur or not def.has("entaille") or epuise or _brule > 0.0 or entaille_a > Etat.temps_jeu:
		return false
	var req: Dictionary = def["entaille"].get("requiert", {})
	return not req.has("technologie") or Technologies.etat(req["technologie"]) in req["etats"]


func _entailler() -> void:
	var e: Dictionary = def["entaille"]
	entaille_a = Etat.temps_jeu + float(e.get("recharge_s", 300.0))
	Etat.ajouter(e.get("ressource", {}))
	Etat.dire("+ " + Donnees.texte_cout(e.get("ressource", {})))
	Etat.essayer("fait:entailler")
	if e.has("evenement"):
		Etat.signaler(e["evenement"])
	maj_marque()
	_revoir_traitement()
	carte.noter_etat(self)


## La marque reste sur le tronc pour toujours : entaille fraîche, puis perlée de résine quand
## l'arbre peut en redonner. Fille du dessin de l'arbre, elle pâlit et disparaît avec lui.
func maj_marque() -> void:
	if entaille_a < 0.0 or sprite == null or not def.get("entaille", {}).has("marque"):
		return
	var m: Dictionary = def["entaille"]["marque"]
	if _marque == null:
		_marque = FabriqueSprites.creer(m)
		var x := float(m.get("x", 0))
		_marque.position = Vector2(-x if sprite.flip_h else x, -float(m.get("y", 12)))
		sprite.add_child(_marque)
	_marque.play("fraiche" if entaille_a > Etat.temps_jeu else "prete")
	queue_redraw()


func _agir(acteur_id: int, meneur: bool) -> void:
	if meneur and est_habitation():
		# le personnage dirigé entre ; un villageois fatigué, lui, s'y repose sans qu'on le suive
		if carte.heros != null and carte.heros.get("distant") != true:
			carte.heros.partie.passer(self)
		return
	if meneur and Defrichage.vise(self):
		Defrichage.agir(self)
		return
	if meneur and Elevage.nourrissable(self):
		Elevage.nourrir(self, acteur_id)
		return
	if entaillable(meneur):
		_entailler()
		return
	if epuise and not def.has("galerie"):
		var rs: Dictionary = def.get("epuisement", {}).get("restes", {})
		Etat.ajouter(rs.get("ressource", {}))
		Etat.essayer("fait:restes")
		restes -= 1
		if restes <= 0:
			self.selectionne = false
		return
	if def.get("action", "") == "batir":
		var p := position
		var rec := str(chantier["recette"])
		var mur := not Enceinte.cloture_de(carte.camp.recette(rec)).is_empty()
		carte.camp.avancer(self)
		if mur and meneur:      # ce même pan s'il n'est pas fini (la porte demande deux gestes), sinon le suivant
			carte.clotures(str(Enceinte.cloture_de(carte.camp.recette(rec))["famille"])).suite.call_deferred(p)
		return
	if def.get("action", "") == "reprendre":
		_reprendre_ballot()
		return
	if def.get("action", "") == "examiner":
		if def.has("fenetre") and carte.cite != null and carte.cite.existe() and carte.heros != null and acteur_id == carte.heros.membre_id:
			carte.heros.partie.hud._ouvrir(str(def["fenetre"]), {"lieu": Transports.cle_de(self)})      # le port et ses navires, la gare et ses trains
			return
		if meneur and Ecuries.s_attelle(self):
			Ecuries.atteler_ou_deteler(self, acteur_id)
			return
		Etat.dire(str(def.get("description", "")))
		Etat.essayer("fait:examiner")
		# le feu d'une autre tribu, quand la nôtre est devenue une cité : ce qu'on peut faire avec elle
		if has_meta("voisins") and carte.cite != null and carte.cite.existe() and carte.heros != null \
				and carte.heros.get("distant") != true and acteur_id == carte.heros.membre_id:
			carte.cite.diplomatie.rencontrer(get_meta("voisins"))
		return
	if Chasse.est_predateur(def) and def.get("action", "") == "effrayer" and not Chasse.a_traquer(self, meneur):
		# crier, agiter les bras : il détale
		var pr: Dictionary = def["comportement"]["predateur"]
		var h: Node2D = carte.humain_proche(position, 1e9)
		_reculer(h.position if h else position + Vector2.LEFT, float(pr.get("recul_s", 15)))
		Etat.dire(pr.get("message_effraye", ""))
		Etat.essayer("fait:effrayer")
		if def.has("evenement"):
			Etat.signaler(def["evenement"])
		return
	if _camp().has("transformations"):
		_travailler(acteur_id)
		return
	if def.has("chasse") and not abattue:
		_frapper(acteur_id, meneur)
		return      # blessée ou abattue : le butin vient du dépeçage
	Etat.retirer(cout_action())
	if eteint:
		rallumer()
		Etat.essayer("fait:rallumer")
		if _si_eteint().has("evenement"):
			Etat.signaler(_si_eteint()["evenement"])
		return
	if sans_fruits():
		_prendre_nu()
		return
	var recolte := _recolte()
	var fois := _d_un_coup(recolte)
	recolte = _multiplier(recolte, fois)
	if fois == _cueillettes() and Repousse.d_un_coup(def) and not Repousse.regle(def).is_empty():
		_prendre_les_restes(recolte)
	if meneur and def.has("chasse") and not Etat.peut_porter(recolte):
		recolte = carte.camp.emporter_ou_laisser(recolte, position)
	else:
		Etat.ajouter(recolte)
	Etat.essayer("fait:" + ("chasser" if abattue else str(def.get("action", ""))))
	Etat.appliquer_besoins(def.get("effet_besoins", {}), acteur_id)
	if def.has("effet_etat") and int(get_meta("joie_le", -1)) != Etat.jour:      # la musique réjouit toute la tribu, une fois par jour
		set_meta("joie_le", Etat.jour)
		Etat.etat_tribu = clampf(Etat.etat_tribu + float(def["effet_etat"]), 0.0, 100.0)
		Etat.besoins_change.emit()
	if str(def.get("action", "")) == "boire" and float(def.get("effet_besoins", {}).get("eau", 0)) > 0.0:
		Etat.remplir_gourde(acteur_id)
	if def.has("prolongation_s"):
		vie += float(def["prolongation_s"]) * Technologies.modificateur(def.get("modificateur_duree", ""))
	if not recolte.is_empty():
		Etat.dire("+ " + Donnees.texte_cout(recolte))
	if def.has("minage"):
		Minage.coup(self)
	if def.get("recrue", false) and not _recruter():
		# refus : le nomade reste avec les siens, on pourra revenir le voir
		if def.has("evenement"):
			Etat.signaler(def["evenement"])
		return
	if def.has("evenement") and not Chasse.est_predateur(def):
		for i in fois:
			Etat.signaler(def["evenement"])
	if def.has("message_action"):
		Etat.dire(str(def["message_action"]))
	# une entrée de grotte, une sortie : on passe de l'autre côté (partie_carte.passer)
	if def.has("passage") and carte.heros != null and carte.heros.get("distant") != true and acteur_id == carte.heros.membre_id and carte.heros.partie.has_method("passer"):
		carte.heros.partie.passer(self)
	var ep: Dictionary = def.get("epuisement", {})
	if not ep.is_empty() and not Creatif.inepuisable(def):
		usages += fois
		if usages >= int(ep.get("apres_usages", 1)):
			_epuiser()
	if def.has("ouvert"):
		usages += fois
		if usages >= int(def["ouvert"]["apres_usages"]):
			_ouvrir_mine()
			Etat.dire(Gisements.texte("percee"))
	if def.has("fosse") or def.has("ouvert"):
		Gisements.creuse(self)
	if def.has("minage") and not epuise:
		Minage.apparence(self)


## La galerie est percée (bloc « ouvert ») : on n'y frappe plus, on y entre.
func _ouvrir_mine() -> void:
	Minage.apparence(self)
	def = def.duplicate()
	def.merge(def["ouvert"], true)
	def.erase("ouvert")
	def.erase("minage")
	def.erase("apres_usages")


func _prendre_nu() -> void:
	var rs: Dictionary = def["epuisement"]["restes"]
	Etat.ajouter(rs.get("ressource", {}))
	Etat.essayer("fait:restes")
	Etat.dire("+ " + Donnees.texte_cout(rs.get("ressource", {})))
	if rs.has("evenement"):
		Etat.signaler(rs["evenement"])
	_epuiser()


## Un buisson qui disparaît ne laisse pas ses branches derrière lui : elles viennent avec les baies (bloc
## « epuisement.restes »), si l'on peut encore les porter.
func _prendre_les_restes(recolte: Dictionary) -> void:
	var rs: Dictionary = def.get("epuisement", {}).get("restes", {})
	var plus := recolte.duplicate()
	for id in rs.get("ressource", {}):
		plus[id] = int(plus.get(id, 0)) + int(rs["ressource"][id]) * int(rs.get("usages", 1))
	if rs.is_empty() or not Etat.peut_porter(plus):
		return
	recolte.merge(plus, true)
	if rs.has("evenement"):
		Etat.signaler(rs["evenement"])


## Un coup porté à une bête (data/chasse.json) : elle sursaute et encaisse selon sa robustesse ; elle
## détale avec sa harde, de plus en plus lente, ou fonce sur le chasseur, ou tombe.
func _frapper(acteur_id: int, meneur: bool) -> void:
	var premier := blessures == 0
	blessures += Chasse.degats(self, meneur)
	confiance = 0
	mache = 0.0
	Chasse.planter_trait(self, meneur)
	queue_redraw()
	var h: Node2D = _acteur(acteur_id)
	_menace = h.position if h else position + Vector2.LEFT
	if _bond <= 0.0:              # en plein bond, rien ne l'arrête
		_sursaut = float(Chasse.reglages("reaction").get("sursaut_s", 0.2))
	_dir_coup = (position - _menace).normalized()
	if carte.effets:
		carte.effets.emettre("touche", position, _dir_coup)
	var tombe := blessures >= Chasse.robustesse(def)
	_fuite_blessee = Etat.temps_jeu + float(Donnees.chasse.get("fuite_blessee_s", 2.0))
	if not troupeau.is_empty():
		troupeau["fuite"] = maxf(float(troupeau["fuite"]), _fuite_blessee)
		troupeau["menace"] = _menace
	if tombe:
		_abattre()
		return
	Etat.essayer("fait:blesser_gibier")
	if Chasse.est_predateur(def):
		_encaisser_en_fauve(h)
		return
	if meneur and premier:
		Etat.dire(str(Donnees.chasse.get("message_touche", "")))
	var rp := Chasse.riposte(def)
	if h != null and not Etat.creatif and _charge.is_empty() and not rp.is_empty() and _rng.randf() < float(rp.get("chance", 0.0)):
		Sons.moment("bete_charge", position, str(def["id"]))
		_charge = {"attente": float(Chasse.reglages("charge").get("annonce_s", 0.9)), "sur": h, "riposte": rp, "reste": 0.0, "touches": []}
		if meneur:
			Etat.dire(str(rp.get("message", "")))


func _acteur(id: int) -> Node2D:
	for h in carte.humains():
		if is_instance_valid(h) and h.membre_id == id:
			return h
	return carte.humain_proche(position, 1e9)


## Un coup arrête l'élan d'un prédateur : trop blessé il s'enfuit, sinon il se retourne contre le chasseur.
func _encaisser_en_fauve(h: Node2D) -> void:
	var c := Chasse.reglages("predateur")
	if h == null or Etat.creatif or blessures >= Chasse.robustesse(def) * float(c.get("fuit_a", 0.75)):
		_lacher_proie()
		_furie = -1.0
		_defend = false
		_recul = 0.0
		_reculer(_menace, float(c.get("fuite_s", 10.0)))
		Etat.dire(str(Donnees.chasse.get("message_repousse", "")))
		return
	if _dort:
		_se_lever()
	if _furie > Etat.temps_jeu and _recul > 0.0:
		return                  # il vient de mordre et recule : le moment de frapper
	_recul = 0.0
	_furie = Etat.temps_jeu + float(c.get("furie_s", 8.0))
	_ennemi = h
	if _aplomb > Etat.temps_jeu and _proie == h:
		return                  # lancé, il ne s'arrête plus : c'est au chasseur de s'écarter
	_lacher_proie()
	_aplomb = Etat.temps_jeu + float(c.get("aplomb_s", 1.6))
	_proie = h
	_reprise = float(c.get("riposte_s", 0.1))
	if position.distance_to(h.position) <= float(c.get("bond_px", 34)) + 10.0:
		_ramasse = float(c.get("ramasse_riposte_s", 0.35))      # à bout portant, il rend le coup plus vite


## Il en veut à quelqu'un en ce moment : il l'a repéré, défend sa grotte ou rend les coups.
func menacant() -> bool:
	return debout_eveille() and (_furie > Etat.temps_jeu or (_proie != null and not fuit()))


## Ni abattu, ni endormi, ni caché.
func debout_eveille() -> bool:
	return not abattue and not epuise and visible and not _dort


## La bête tombe : elle quitte sa harde et reste au sol, à dépecer.
func _abattre() -> void:
	_butin = _recolte()
	for id in traits:
		_butin[id] = int(_butin.get(id, 0)) + int(traits[id])
	_carcasse_s = float(Chasse.reglages("reaction").get("carcasse_s", 360))
	_lacher_proie()
	if not troupeau.is_empty():
		troupeau["membres"].erase(self)
		troupeau = {}
	_tomber(true)
	carte.noter_etat(self)


## Le corps bascule sur le flanc, les pattes de côté (anime : on le voit tomber).
func _tomber(anime: bool) -> void:
	abattue = true
	_peur = "calme"
	_charge = {}
	_sursaut = 0.0
	visible = true
	if sprite == null:
		return
	var c := Chasse.reglages("reaction")
	_vue = ""
	sprite.play("idle" if sprite.sprite_frames.has_animation("idle") else sprite.sprite_frames.get_animation_names()[0])
	sprite.pause()
	sprite.frame = 0
	var sens := -1.0 if sprite.flip_h else 1.0
	var aplati := float(c.get("aplati", 0.8))
	var ou := Vector2(sens * _haut_dessin() / 2.0, -_largeur * aplati * 0.4).round()
	var ombre := float(c.get("ombre", 0.86))
	sprite.modulate = Color(ombre, ombre, ombre, sprite.modulate.a)
	queue_redraw()
	if not anime:
		sprite.rotation = sens * PI / 2.0
		sprite.scale = Vector2(aplati, 1.0)
		sprite.position = ou
		return
	sprite.position = Vector2.ZERO
	var duree := float(c.get("chute_s", 0.45))
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "rotation", sens * PI / 2.0, duree)
	tw.tween_property(sprite, "scale", Vector2(aplati, 1.0), duree)
	tw.tween_property(sprite, "position", ou, duree)
	tw.chain().tween_callback(func(): if carte.effets: carte.effets.emettre("poussiere_chute", position))


## Même règle que la rencontre de la vue de côté (data/population.json « rencontre ») : l'inconnu
## rejoint la tribu si elle va assez bien, ou contre une parure offerte. Renvoie vrai s'il vient.
func _recruter() -> bool:
	var r: Dictionary = Donnees.population["rencontre"]
	var accepte := Etat.moyenne_besoins() >= float(r["besoins_min"])
	var cadeau: String = r.get("cadeau", "")
	if not accepte and cadeau != "" and Etat.possede({cadeau: 1}):
		Etat.retirer({cadeau: 1})
		Etat.essayer("fait:cadeau")
		accepte = true
	if not accepte:
		Etat.refuser(r["message_refus"] % def.get("nom", "L'inconnu").capitalize())
		return false
	carte.position_arrivee = position
	var id := Etat.ajouter_membre(-1, int(def.get("variante_recrue", -1)))
	# au-dessus de sa tête, même si le joueur tient la touche de cueillette (critique du 23/12)
	Etat.alerter(id, r["message_accueil"] % Etat.membre(id)["nom"])
	if r.has("evenement_accueil"):
		Etat.signaler(r["evenement_accueil"])
	return true


## Plante à fruits : hors de ses « saisons_recolte », elle se montre dépouillée (l'image
## « cueillie »), en saison elle reprend ses fruits. Appelé à la pose et à chaque changement de saison.
## « hors_saison »: « cache » (champignons, céréales et légumes sauvages) : hors saison, la plante
## n'est pas là du tout (demande d'Axel : les ressources n'apparaissent qu'à leur saison).
func maj_saison() -> void:
	if sprite != null and str(def.get("categorie", "")) in Donnees.saisons.get("neige", {}).get("dessous", []):
		# fleurs et champignons sans récolte : sous la neige jusqu'au printemps
		if not def.has("saisons_recolte"):
			visible = not epuise and not (carte.fane_l_hiver(position) and not Etat.creatif)
			if not visible:
				self.selectionne = false
			return
	if not def.has("saisons_recolte") or sprite == null:
		return
	var en_saison: bool = Etat.saison().get("id", "") in def["saisons_recolte"]
	if def.get("hors_saison", "") == "cache":
		# cueillie sans image « dépouillée », la plante reste absente jusqu'à sa repousse
		visible = en_saison and not (epuise and not def.get("epuisement", {}).has("animation_epuise"))
		if not en_saison:
			self.selectionne = false
	if epuise:
		return
	var ae: String = def.get("epuisement", {}).get("animation_epuise", "")
	var voulue: String = sprite.sprite_frames.get_animation_names()[0] if en_saison else ae
	if voulue != "" and sprite.animation != voulue and sprite.sprite_frames.has_animation(voulue):
		sprite.play(voulue)
	if not en_saison:
		self.selectionne = false


func _epuiser() -> void:
	var ep: Dictionary = def.get("epuisement", {})
	epuise = true
	self.selectionne = false
	if carte.en_3d() and str(def.get("action", "")) == "miner":
		carte.vue3d.physique.gerbe("roche_brisee", position, Vector2.ZERO)      # elle éclate pour de bon, ses morceaux roulent
	var revient_ailleurs := not Repousse.regle(def).is_empty()
	if not Etat.invite and not Etat.creatif and revient_ailleurs and carte.repousse.partir(self):
		_s_effacer()
		carte.laisser_repousser(self)
		return
	if cle == "" and ep.get("disparait", false):
		carte.retirer_objet(self)      # posé en jeu, il ne repoussera pas : rien à garder
		return
	restes = int(ep.get("restes", {}).get("usages", 0)) if ep.has("animation_epuise") else 0
	if ep.has("repousse_s") and not (Etat.creatif and revient_ailleurs):      # en créatif, ce qu'on abat ne revient pas
		repousse_restante = float(ep["repousse_s"])
	_revoir_traitement()
	if ep.has("animation_epuise") and sprite and sprite.sprite_frames.has_animation(ep["animation_epuise"]):
		sprite.play(ep["animation_epuise"])
	else:
		if str(def.get("action", "")) == "abattre":
			ArbreTombant.faire_tomber(self, carte.humain_proche(position, 60.0))
		visible = false
		# l'objet disparaît : il laisse sa trace (souche, éboulis, front de taille…)
		if ep.has("trace") and carte.traces:
			# au bout d'une mine, la galerie continue : des gravats, pas un nouveau pan de roche
			var mine: bool = carte.gen.est_mine(carte.gen.rang_grotte(position))
			carte.traces.ajouter("eboulis" if mine else str(ep["trace"]), position.x, 0.0, position.y)
	carte.noter_etat(self)
	Gisements.front_vide(self)


## Ce qu'on vient de prendre s'efface en un clin d'œil au lieu de sauter hors de l'image.
func _s_effacer() -> void:
	if sprite == null or not carte.en_vue(position) or not is_inside_tree():
		return
	var s := sprite
	sprite = null
	var m := material
	s.reparent(get_parent())
	s.use_parent_material = false
	s.material = m
	s.pause()
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, float(Donnees.repousse.get("fondu_s", 0.25)))
	tw.tween_callback(s.queue_free)


## Hors de l'écran, une bête ou un poisson ne vit plus à chaque image : la carte le fait avancer quelques fois par
## seconde, chacun à son tour (carte._suivre_au_loin), et le réveille quand il approche de l'écran.
var au_loin := false


func _process(delta: float) -> void:
	if (def.has("comportement") or def.has("aquatique")) and not carte.en_vue(position):
		set_process(false)
		if not au_loin:
			au_loin = true
			carte.endormir(self)
		return
	# en 3D, on voit de tous les côtés : une bête un peu loin vit une image sur deux, son modèle lisse son chemin
	if carte.en_3d() and def.has("comportement") and carte.heros != null and position.distance_squared_to(carte.heros.position) > 57600.0:
		_en_retard += delta
		if (Engine.get_process_frames() + index) % pas_de_vie != 0:
			return
		delta = _en_retard
	_en_retard = 0.0
	_vivre(delta)


var _en_retard := 0.0
var pas_de_vie := 2                    # une image sur tant : 4 quand la vue en 3D ne la montre elle-même qu'une image sur quatre (vue_3d._recenser)


## Revenue près de l'écran : elle bouge de nouveau à chaque image.
func reveiller() -> void:
	au_loin = false
	set_process(true)
	if sprite != null and sprite.is_playing():
		sprite.set_process_internal(true)


## Un pas de vie au loin ; son image, que personne ne voit, ne s'anime pas.
func vivre_au_loin(delta: float) -> void:
	_vivre(delta)
	set_process(false)
	if sprite != null:
		sprite.set_process_internal(false)


func _vivre(delta: float) -> void:
	if _lumiere != null and _lueur > 0.0:
		# la lumière d'un feu vacille (data « lumiere.scintillement »)
		_t_lueur += delta
		var force: float = carte.cycle.force_des_feux() if carte.cycle != null else 1.0
		_lumiere.energy = _energie * force * (1.0 + _lueur * (0.6 * sin(_t_lueur * 11.0 + index) + 0.4 * sin(_t_lueur * 6.7 + index * 0.5)))
	elif _lumiere != null and def.get("lumiere", {}).get("selon_jour", false) and carte.cycle != null:
		# lumière du dehors (sortie d'une grotte, puits de jour) : elle suit l'heure
		var l: Dictionary = def["lumiere"]
		var nuit := clampf(float(carte.cycle.ciel_a(Etat.heure())["etoiles"]), 0.0, 1.0)
		var teinte := Donnees.couleur(l["couleur"]).lerp(Donnees.couleur(str(l.get("couleur_nuit", l["couleur"]))), nuit)
		_lumiere.energy = _energie * lerpf(1.0, float(l.get("nuit", 0.1)), nuit)
		_lumiere.color = teinte
		if _clarte != null:
			var eclat := float(def["clarte"].get("eclat", 1.0))
			_clarte.modulate = Color(teinte.r * eclat, teinte.g * eclat, teinte.b * eclat)
	if _brule > 0.0:
		_bruler(delta)
	if epuise and repousse_restante > 0.0:
		repousse_restante -= delta
		if repousse_restante <= 0.0:
			epuise = false
			usages = 0
			minage_reste.clear()
			visible = true
			if sprite:
				sprite.play(sprite.sprite_frames.get_animation_names()[0])
				maj_saison()
				if def.has("minage"):
					# les crues ont rapporté du gravier : la veine reprend son aspect
					Minage.apparence(self)
			var tr: String = def.get("epuisement", {}).get("trace", "")
			if tr != "" and carte.traces:
				carte.traces.retirer_a(tr, position.x, position.y)
			carte.noter_etat(self)
	if _marque != null and _marque.animation == "fraiche" and entaille_a <= Etat.temps_jeu:
		maj_marque()          # la résine a de nouveau perlé
		_revoir_traitement()
	if vie > 0.0:
		# la pluie et la neige usent le feu plus vite (data/meteo.json « usure_feu »)
		var m := Etat.meteo(carte.biome_climat_a(position))
		var usure := 1.0
		if m.has("usure_feu"):
			usure = lerpf(1.0, float(m["usure_feu"]), float(m["force"]))
		vie -= delta * usure
		_maj_flammes()
		if vie <= 0.0 and not _si_eteint().is_empty():
			_eteindre()
		elif vie <= 0.0:
			var f: Dictionary = def.get("fin_de_vie", {})
			if f.has("trace") and carte.traces:
				carte.traces.ajouter(f["trace"], position.x, 0.0, position.y)
			carte.retirer_objet(self)
			if f.has("devient"):          # la braise meurt, le tronc noirci reste
				carte.placer_objet(str(f["devient"]), position)
			return
	if abattue and not epuise:
		_carcasse_s -= delta
		if _carcasse_s <= 0.0:
			_epuiser()      # les charognards sont passés
			return
	elif def.has("comportement") and not epuise and sprite:
		if not _sursauter(delta):
			_bouger(delta)
		if selectionne and def.has("chasse"):
			queue_redraw()      # les chasseurs arrivent, l'arme change : les symboles suivent
		if carte.effets and not abattue and not def["comportement"].has("voler"):
			carte.effets.souffler(self, delta, _largeur, _hauteur_image(), sprite.flip_h)
	elif def.has("aquatique") and not epuise and sprite:
		_nager(delta)
	if sprite and not carte.en_3d():
		# un grand élément qui cache le personnage devient translucide
		var h: Node2D = carte.heros
		var devant := _surveille and _cache_le_but()
		if h == null or not devant and (sprite.modulate.a >= 1.0 and (absf(h.position.x - position.x) > _largeur or absf(h.position.y - position.y) > 200.0)):
			if _surveille:
				_surveille = false
				_revoir_traitement()
			return      # personne derrière : rien à faire (la plupart des arbres, la plupart du temps)
		# réglages : data/carte/generation.json « translucide » (test en conditions réelles, 20/12 :
		# à 0,5 deux ou trois couronnes l'une sur l'autre cachaient encore tout le personnage)
		var tr: Dictionary = Donnees.carte.get("translucide", {})
		var cache := false
		if h.position.y < position.y - 2 and _peut_cacher() and def.get("cloture", {}).get("role", "") != "porte":      # une porte s'ouvre
			# tête, corps ou pieds derrière lui : il suffit qu'un seul soit caché
			var r := rect_clic()
			cache = [22.0, 12.0, 3.0].any(func(y): return r.has_point(h.position - Vector2(0, y)) \
				and (not def.has("camp") or FabriqueSprites.peint(sprite, h.position - Vector2(0, y), 3.0)))
		var a := 1.0
		if cache:      # un bâtiment laisse voir le personnage sans disparaître (critique du 24/12, étal du comptoir)
			a = float(tr.get("alpha_batiment_cache", 0.5)) if def.has("camp") else float(tr.get("alpha", 0.5))
		elif devant:      # pour un objet montré par la flèche, une hutte ne disparaît pas (critique du 24/12)
			a = float(tr.get("alpha_batiment", 0.6)) if def.has("camp") else float(tr.get("alpha", 0.5))
		if cache and "cache_a" in h:
			h.cache_a = Engine.get_process_frames()      # le personnage se cerne d'un liseré clair
		if _devant != null:
			a = 1.0      # un foyer bas et ouvert : effacer ses seules pierres du fond le coupait net en deux
		sprite.modulate.a = move_toward(sprite.modulate.a, a, delta * 3.0)
		for x in _pieces:
			x.modulate.a = sprite.modulate.a
		for f in _flammes:      # le feu d'un four s'efface avec lui
			for s in [f["vive"], f["faible"]]:
				if s != null:
					s.modulate.a = sprite.modulate.a


# ------------------------------------------------------------------ bêtes
var _fige := false               # décor qui ne s'anime pas (voir _figer)
var _envol := 0.0                # temps depuis l'envol
var _dir_envol := Vector2.RIGHT
var _hauteur_vol := 0.0          # hauteur de l'oiseau au-dessus de son ombre
var _offset_sol := 0.0           # décalage d'origine de l'image (posée au sol)
var biome := ""                  # biome où la bête est née : elle y reste
var troupeau: Dictionary = {}    # harde partagée par ses membres (centre, cible, fuite…), ou {}
var _decalage := Vector2.ZERO    # place de la bête dans sa harde
var _retard := 0.0               # distance de la bête à sa place dans la harde


## Une bête erre dans son biome ; une harde se déplace ensemble autour d'un centre qui dérive, et
## fuit ensemble dès qu'un de ses membres voit le personnage de trop près (data : comportement).
func _bouger(delta: float) -> void:
	if _reseau_s > 0.0:
		_suivre_reseau(delta)
		return
	var c: Dictionary = def["comportement"]
	if c.has("predateur") and _chasser(c["predateur"], delta):
		return
	if _foncer(delta):
		return
	if mache > 0.0:
		mache -= delta
		_animer("idle", Vector2.ZERO)
		return
	if c.has("curieux") and carte.ames != null and carte.ames.tenir(self, delta):
		return
	var cr: Dictionary = c.get("craintif", {})
	var h: Node2D = carte.joueur_proche(position)
	if _peur == "cache":
		_cache -= delta
		if _cache <= 0.0:
			_peur = "calme"
			visible = true
		return
	if _peur == "envol":
		_voler(cr, delta)
		return
	var v_fuite := float(cr.get("vitesse_fuite_px_s", 60))
	if blessures > 0:
		# une bête blessée faiblit : on peut la suivre et la rattraper
		v_fuite *= lerpf(1.0, float(Donnees.chasse.get("ralenti_blesse", 0.6)), minf(1.0, float(blessures) / Chasse.robustesse(def)))
	v_fuite *= _essouffler(delta)
	if h != null and def.has("chasse") and _peur == "fuite" and Elevage.chien(carte, h.position, float(Elevage.conf("chien")["chasse_px"])) != null:
		v_fuite *= float(Elevage.conf("chien")["rabat"])      # le chien la serre de près
	# alerte
	var menace := Vector2(INF, INF)
	if not cr.is_empty() and h != null:
		var d := position.distance_to(h.position)
		# plus on approche doucement, plus on vient près (data/chasse.json « approche »)
		var bruit := Chasse.bruit(h) * Elevage.mefiance(self, h)      # de quoi manger en main, elle laisse venir
		if d < float(cr.get("fuite_px", 40)) * bruit or _surprise > 0.0 or (_peur == "fuite" and d < float(cr.get("alerte_px", 80)) * 1.4):
			menace = h.position
		elif not cr.get("envol", false):
			_guetter(h, d < float(cr.get("alerte_px", 80)) * bruit, delta)
		if menace.x != INF:
			if not troupeau.is_empty():
				troupeau["fuite"] = Etat.temps_jeu + 2.5     # fin de la fuite de toute la harde
				troupeau["menace"] = h.position
	if not troupeau.is_empty() and float(troupeau["fuite"]) > Etat.temps_jeu:
		menace = troupeau["menace"]
	if _fuite_blessee > Etat.temps_jeu:
		menace = _menace
	if menace.x != INF:
		var dir := (position - menace).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		if cr.get("envol", false) and sprite.sprite_frames.has_animation("vol"):
			# un oiseau ne court pas : il s'envole, s'éloigne en montant puis disparaît un moment
			_peur = "envol"
			_perdre_une_plume(cr)
			_dir_envol = dir.rotated(_rng.randf_range(-0.4, 0.4))
			if absf(_dir_envol.y) > absf(_dir_envol.x) * PENTE_PROFIL:
				# vu de profil, il part en biais, du côté où il penche déjà
				_dir_envol = Vector2(1.0 if _dir_envol.x >= 0.0 else -1.0, signf(_dir_envol.y) * PENTE_PROFIL).normalized()
			_envol = 0.0
			selectionne = false
			Sons.moment("envol", position, str(def["id"]))
			return
		if _peur != "fuite" and _fuite_blessee <= Etat.temps_jeu:
			# un instant de surprise : elle dresse la tête avant de détaler
			_surprise += delta
			if _surprise < float(Chasse.reglages("approche").get("surprise_s", 0.3)):
				_animer("idle", menace - position)
				return
		_surprise = 0.0
		if _peur != "fuite":
			Sons.moment("bete_fuit", position, str(def["id"]))
		_peur = "fuite"
		var pris := _fuir(menace, v_fuite * delta)
		if pris == Vector2.ZERO:
			# acculée : elle fait face au lieu de courir sur place
			_animer("idle", menace - position)
			return
		_animer("fuite", pris)
		if carte.effets:
			carte.effets.pas(self, "fuite")
			_perdre_du_sang(v_fuite * delta)
		if troupeau.is_empty() and cr.has("terrier") and h and position.distance_to(h.position) > float(cr.get("fuite_px", 40)) * 1.3 \
				and _rng.randf() < delta * 0.6:
			_peur = "cache"
			_cache = float(cr.get("cache_s", 10))
			visible = false
			selectionne = false
		return
	if _peur == "fuite":
		_peur = "calme"
		_apres_fuite()
	if _aguets > 0.0 and h != null:
		# tête levée, elle regarde d'où vient le bruit au lieu de brouter
		if not troupeau.is_empty():
			troupeau["cible"] = troupeau["centre"]
		_animer("idle", h.position - position)
		return
	# des humains curieux s'arrêtent et regardent celui qui approche
	var cu: Dictionary = c.get("curieux", {})
	if not cu.is_empty() and h != null and position.distance_to(h.position) < float(cu.get("arret_px", 60)):
		if not troupeau.is_empty():
			troupeau["cible"] = troupeau["centre"]
		_animer("idle", h.position - position)
		return
	var v := float(c.get("vitesse_px_s", 15))
	if not troupeau.is_empty():
		_suivre_troupeau(c, v, delta)
		return
	_pause -= delta
	if _pause > 0.0:
		_animer("idle", Vector2.ZERO)
		return
	var vers := _cible - position
	if vers.length() < 2.0:
		var ps: Array = c.get("pause_s", [1.5, 4.0])
		_pause = _rng.randf_range(float(ps[0]), float(ps[1]))
		_cible = _route_de_profil(_point_du_biome(_origine, float(c.get("rayon_px", 60))))
		return
	if _profil_seul() and absf(vers.y) > absf(vers.x) * 1.2:
		_cible = position      # un détour l'a mise à la verticale de son but : elle en choisit un autre
		return
	var dd := _contourner(vers.normalized(), minf(v * delta, vers.length()))
	if dd != Vector2.ZERO:
		_animer("marche", dd)
	else:
		_cible = position


## Le meneur (premier membre encore là) fait dériver le centre de la harde dans son biome ; chacun
## garde sa place autour du centre.
func _suivre_troupeau(c: Dictionary, v: float, delta: float) -> void:
	var t := troupeau
	if float(t["fuite"]) > Etat.temps_jeu:
		return
	var meneur: Node = null
	for m in t["membres"]:
		if is_instance_valid(m) and m.visible and not m.epuise:
			meneur = m
			break
	var ecart := float(c.get("troupeau", {}).get("ecart_px", 18))
	if meneur == self:
		t["pause"] = float(t["pause"]) - delta
		# le centre n'avance que si la harde suit : personne ne reste en arrière
		var retard := 0.0
		for m in t["membres"]:
			if is_instance_valid(m) and m.visible:
				retard = maxf(retard, m._retard)
		var vc: Vector2 = t["cible"] - t["centre"]
		if retard > ecart * 2.0:
			vc = Vector2.ZERO
			t["pause"] = maxf(float(t["pause"]), 0.5)
		if vc.length() < 2.0:
			if t["pause"] <= 0.0:
				var ps: Array = c.get("pause_s", [1.5, 4.0])
				t["pause"] = _rng.randf_range(float(ps[0]), float(ps[1])) * 2.0
				t["cible"] = _point_du_biome(t["centre"], float(c.get("rayon_px", 60)) * 1.5)
		else:
			t["centre"] = t["centre"] + vc.normalized() * minf(v * 0.6 * delta, vc.length())
	if _decalage == Vector2.ZERO:
		_decalage = position - t["centre"]
	if _voir_les_voisines(delta) and _poussee.length() > 0.1:
		# trop serrée : sa place dans la harde se décale, elle y va d'un pas tranquille ; loin des
		# autres, elle les rejoint d'abord
		var chez_elle: bool = position.distance_to(t["centre"] + _decalage) < _espace * 1.5
		_decalage = position - t["centre"] + _poussee * _espace * 0.6 if chez_elle else _decalage + _poussee * _espace * 0.1
		_decalage = _decalage.limit_length(_etalement())
	var but: Vector2 = t["centre"] + _decalage
	var vers := but - position
	_retard = vers.length()
	# arrêtée, une bête ne repart que si sa place s'est vraiment éloignée : sans cette marge, elle
	# passait de l'arrêt à la marche d'une image à l'autre et l'animation tressautait
	var arret := 5.0 if sprite.animation.begins_with("idle") else 2.0
	if vers.length() < arret:
		_animer("idle", Vector2.ZERO)
		return
	# une bête distancée trotte pour rejoindre les autres
	var allure := v * (1.8 if _retard > ecart * 2.0 else 1.0)
	var d := _contourner(vers.normalized(), minf(allure * delta, vers.length()))
	if d != Vector2.ZERO:
		_animer("marche", d)
	else:
		# bloquée (arbre, eau) : elle prend une autre place dans la harde
		_decalage = _decalage.rotated(_rng.randf_range(0.8, 2.4)) * 0.8
		_animer("idle", Vector2.ZERO)


# --- la harde ne s'entasse pas (data/carte/generation.json « faune.espace »)
var _espace := 0.0               # la place qu'elle aime garder autour d'elle, propre à chacune
var _poussee := Vector2.ZERO     # de quel côté s'écarter de ses voisines
var _coudoie := 0.0              # temps avant de regarder de nouveau ses voisines


## Quelques fois par seconde seulement, et jamais toutes à la même image : la bête regarde qui la serre
## dans sa harde et de quel côté s'écarter. Vu de haut, deux bêtes l'une derrière l'autre se touchent
## plus vite des yeux en largeur qu'en profondeur (« profondeur »).
func _voir_les_voisines(delta: float) -> bool:
	_coudoie -= delta
	if _coudoie > 0.0:
		return false
	var conf: Dictionary = Donnees.carte.get("faune", {}).get("espace", {})
	var periode := float(conf.get("periode_s", 0.25))
	if _espace <= 0.0:
		# à chacune la sienne, toujours la même : l'écart n'est jamais régulier
		var part := float(absi(hash(cle + def["id"])) % 1000) / 1000.0
		var entre: Array = conf.get("part_largeur", [0.55, 0.95])
		var tr: Dictionary = def["comportement"].get("troupeau", {})
		_espace = _largeur * lerpf(float(entre[0]), float(entre[1]), part) if tr.has("taille") else float(tr.get("ecart_px", 18))
		_coudoie = periode * part
	else:
		_coudoie = periode
	var profondeur := float(conf.get("profondeur", 1.7))
	_poussee = Vector2.ZERO
	for m in troupeau["membres"]:
		if m == self or not is_instance_valid(m) or not m.visible:
			continue
		var d: Vector2 = position - m.position
		d.y *= profondeur
		var lim: float = (_espace + maxf(m._espace, _espace * 0.6)) / 2.0
		var l := d.length()
		if l >= lim:
			continue
		if l < 1.0:
			d = Vector2.from_angle(float(get_instance_id() % 628) / 100.0)
			l = 1.0
		_poussee += Vector2(d.x, d.y / profondeur) / l * (1.0 - l / lim)
	_poussee = _poussee.limit_length(1.0)
	return true


## Jusqu'où une bête se tient du centre de sa harde : plus elles sont nombreuses et grosses, plus elles
## s'étalent, sans jamais se disperser.
func _etalement() -> float:
	var serre := float(def["comportement"]["troupeau"].get("ecart_px", 18)) * 2.5
	return clampf(_espace * sqrt(float(troupeau["membres"].size())) * 0.8, serre,
		float(Donnees.carte.get("faune", {}).get("espace", {}).get("etalement_max_px", 95)))


## Un gros oiseau qui s'envole laisse parfois une plume au sol (« plume » de son bloc craintif : la chance).
func _perdre_une_plume(cr: Dictionary) -> void:
	if not cr.has("plume") or Etat.invite or not carte.au_grand_air(position):
		return
	if float(absi(hash([Etat.graine, cle, int(Etat.temps_jeu)])) % 1000) / 1000.0 < float(cr["plume"]) and carte.eau_a(position) == 0:
		carte.placer_objet("plume_sol", position)


## Envol (data/carte/generation.json « envol ») : l'oiseau bat des ailes, file en montant (l'image
## s'élève au-dessus de son ombre, qui rapetisse), puis disparaît cache_s secondes et revient se
## poser chez lui.
func _voler(cr: Dictionary, delta: float) -> void:
	var conf: Dictionary = Donnees.carte.get("envol", {})
	_envol += delta
	var duree := float(conf.get("duree_s", 2.5))
	var haut := minf(float(cr.get("plafond_px", 60)), float(conf.get("hauteur_max_px", 60)))
	position += _dir_envol * float(cr.get("vitesse_fuite_px_s", 60)) * float(conf.get("facteur_vitesse", 1.4)) * delta
	_hauteur_vol = haut * clampf(_envol / (duree * 0.6), 0.0, 1.0)
	sprite.offset.y = _offset_sol - round(_hauteur_vol)
	_animer("vol", _dir_envol)
	queue_redraw()
	if _envol >= duree:
		_peur = "cache"
		_cache = float(cr.get("cache_s", 20))
		visible = false
		_hauteur_vol = 0.0
		sprite.offset.y = _offset_sol
		position = _origine
		_cible = _origine
		_animer("idle", Vector2.ZERO)
		queue_redraw()


## Après une fuite, la harde se reforme là où ses membres se sont arrêtés (si c'est encore leur
## biome, sinon elle y revient) ; la bête seule reprend son errance.
func _apres_fuite() -> void:
	_cap = Vector2.ZERO
	if troupeau.is_empty():
		_origine = _chez_soi(position, _origine)
		_cible = _origine
		return
	var t := troupeau
	t["fuite"] = -1.0
	t["cap"] = Vector2.ZERO
	var somme := Vector2.ZERO
	var n := 0
	for m in t["membres"]:
		if is_instance_valid(m):
			somme += m.position
			n += 1
	var centre := somme / maxf(1.0, float(n))
	# une harde passée des deux côtés d'un étang n'a pas son centre dans l'eau
	if carte.eau_bloque(centre):
		centre = position
	t["centre"] = _chez_soi(centre, t["centre"])
	t["cible"] = t["centre"]
	var large := _etalement()
	for m in t["membres"]:
		if is_instance_valid(m):
			m._decalage = (m.position - centre).limit_length(large)


## Où s'installer après une fuite finie en p : sur place si c'est encore son biome ; sinon chez elle
## (ancien), ou au plus près de p dans son biome quand l'eau coupe le chemin du retour.
func _chez_soi(p: Vector2, ancien: Vector2) -> Vector2:
	if biome == "" or carte.biome_a(p) == biome:
		return p
	var vers := ancien - p
	if _route_libre(p, vers.normalized(), vers.length()) >= vers.length():
		return ancien
	var mieux := ancien
	var dmin := INF
	for k in 16:
		var dir := Vector2.RIGHT.rotated(TAU * k / 16.0)
		var l := _route_libre(p, dir, 240.0)
		var d := 16.0
		while d <= l and d < dmin:
			if carte.biome_a(p + dir * d) == biome:
				dmin = d
				mieux = p + dir * d
			d += 16.0
	return mieux


## Un point de terre libre de son biome autour de p, à moins de r, qu'on rejoint en ligne droite
## sans quitter le biome ni traverser l'eau ; p lui-même à défaut.
func _point_du_biome(p: Vector2, r: float) -> Vector2:
	for _k in 6:
		var q := p + Vector2(_rng.randf_range(-r, r), _rng.randf_range(-r, r) * 0.7)
		var ok := true
		var n := int(p.distance_to(q) / 8.0) + 1
		for i in range(1, n + 1):
			var e := p.lerp(q, float(i) / n)
			if (biome != "" and carte.biome_a(e) != biome) or carte.eau_bloque(e) or carte.roche_bloque(e):
				ok = false
				break
		if ok and carte.libre(q, 3.0, self):
			return q
	return p


var _cap := Vector2.ZERO         # direction de fuite choisie, gardée un moment
var _cap_fin := 0.0              # temps restant avant de la revoir


var _sur_place := Vector2.INF
var _sur_place_t := -10.0


## Fuit la menace sans buter contre l'eau (data/carte/generation.json « fuite ») : la bête regarde
## devant elle ; si l'eau barre la route, elle choisit le meilleur passage le long de la rive et s'y
## tient. Une harde prend la même direction. Renvoie la direction prise (nulle : acculée).
func _fuir(menace: Vector2, longueur: float) -> Vector2:
	var conf: Dictionary = Donnees.carte.get("fuite", {})
	_cap_fin -= get_process_delta_time()
	# acculée dans un cul-de-sac (elle court sans avancer) : elle force le passage, au ras du chasseur
	if Etat.temps_jeu - _sur_place_t > float(conf.get("cul_de_sac_s", 0.6)):
		if Etat.temps_jeu - _sur_place_t < 2.0 and position.distance_to(_sur_place) < float(conf.get("cul_de_sac_px", 14)):
			var issue := _choisir_cap(menace, conf, true, true)
			if issue != Vector2.ZERO:
				_cap = issue
				_cap_fin = 1.2
		_sur_place = position
		_sur_place_t = Etat.temps_jeu
	if _cap == Vector2.ZERO or _cap_fin <= 0.0:
		_cap = _choisir_cap(menace, conf)
		_cap_fin = float(conf.get("cap_s", 0.4))
	var vers := _cap
	if not troupeau.is_empty() and _cap != Vector2.ZERO:
		# en courant, chacune garde sa ligne : elle dévie un peu, presse ou ralentit selon qui la serre
		_voir_les_voisines(get_process_delta_time())
		if _poussee != Vector2.ZERO:
			vers = _cap.rotated(clampf(_cap.cross(_poussee), -0.6, 0.6))
			longueur *= 1.0 + 0.2 * _cap.dot(_poussee)
	var pris := _contourner(vers, longueur) if _cap != Vector2.ZERO else Vector2.ZERO
	if pris == Vector2.ZERO:
		# un arbre, un rocher : elle cherche tout de suite une issue qui les évite aussi
		_cap = _choisir_cap(menace, conf, true)
		_cap_fin = float(conf.get("cap_s", 0.4))
		if _cap != Vector2.ZERO:
			pris = _contourner(_cap, longueur)
	return pris


## Meilleure direction pour s'éloigner de la menace : tout droit si l'eau est loin, sinon la mieux
## dégagée. barree : le chemin direct est bouché par un élément solide, il faut l'éviter aussi.
func _choisir_cap(menace: Vector2, conf: Dictionary, barree := false, percee := false) -> Vector2:
	var vue := float(conf.get("vue_px", 72))
	var droit := (position - menace).normalized()
	if droit == Vector2.ZERO:
		droit = Vector2.RIGHT
	var avant: Vector2 = troupeau.get("cap", Vector2.ZERO) if not troupeau.is_empty() else _cap
	var choix := droit
	if barree or _route_libre(position, droit, vue) < vue:
		var ecart := 6.0 if percee else minf(float(conf.get("ecart_menace_px", 24)), position.distance_to(menace) * 0.7)
		var mieux := -INF
		choix = Vector2.ZERO
		for k in 16:
			var dir := droit.rotated(TAU * k / 16.0)
			var l := _route_libre(position, dir, vue)
			if l > 0.0 and barree:
				l = _route_degagee(dir, l if percee else minf(l, vue * 0.5))
			if l <= 0.0:
				continue
			var bout := position + dir * l
			# elle peut filer à côté de la menace, jamais dessus
			if Geometry2D.get_closest_point_to_segment(menace, position, bout).distance_to(menace) < ecart:
				continue
			var note := bout.distance_to(menace) + l + dir.dot(avant) * float(conf.get("constance_px", 30))
			if percee:
				note = l
			if note > mieux:
				mieux = note
				choix = dir
	if not troupeau.is_empty():
		troupeau["cap"] = choix
	return choix


## Distance qu'on peut parcourir depuis p vers dir avant de rencontrer l'eau ou une paroi de grotte (au plus portee).
func _route_libre(p: Vector2, dir: Vector2, portee: float) -> float:
	var d := 0.0
	while d < portee:
		var suivant := minf(d + 8.0, portee)
		var q := p + dir * suivant
		if (carte.eau_bloque(q) and not carte.sur_pont(q)) or carte.roche_bloque(q) or carte.enceinte.bloque(q, 3.0, self):
			return d
		d = suivant
	return portee


## Comme _route_libre depuis la bête, arbres et rochers compris (plus coûteux : si besoin seulement).
func _route_degagee(dir: Vector2, portee: float) -> float:
	var d := 0.0
	while d < portee:
		if not carte.libre(position + dir * (d + 4.0), 3.0, self):
			return d
		d += 4.0
	return portee


## Avance vers dir, ou de biais si un obstacle barre la route. Renvoie la direction prise.
func _contourner(dir: Vector2, longueur: float, large := false) -> Vector2:
	for a in ([0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8] if large else [0.0, 0.6, -0.6, 1.2, -1.2]):
		var d := dir.rotated(a)
		if a != 0.0 and _profil_seul() and (d.x * dir.x <= 0.0 or absf(d.y) > absf(d.x) * 1.2):
			continue      # vue seulement de profil : pas de détour à la verticale ni en arrière
		if _pas(d, longueur):
			return d
	return Vector2.ZERO


## Un pas dans la direction dir s'il mène à un endroit libre ; renvoie vrai s'il est fait.
## Au calme, une bête ne sort pas de son biome (en fuyant, si ; elle y revient ensuite).
func _pas(dir: Vector2, longueur: float) -> bool:
	var p := position + dir * longueur
	if biome != "" and _peur != "fuite" and carte.biome_a(p) != biome and carte.biome_a(position) == biome:
		return false
	if longueur > 5.0 and carte.enceinte.traverse(position, p, 3.0, self):
		return false      # un bond n'enjambe pas la palissade
	if carte.libre(p, 3.0, self) or ((_proie != null or _peur == "fuite") and not carte.libre(position, 3.0, self) \
			and not carte.roche_bloque(p) and (not carte.eau_bloque(p) or carte.eau_bloque(position))):
		# (une bête coincée contre un obstacle s'en dégage, sans entrer dans l'eau ni la paroi)
		position = p
		return true
	return false


## Un élément du décor figé reste sur la première image de son animation.
func _figer() -> void:
	if sprite:
		sprite.pause()
		sprite.frame = 0


## Chaque bête (chaque plante animée) part d'une image au hasard et à sa propre cadence : une
## harde ne broute pas d'un même mouvement (demande d'Axel du 18/12).
func _desynchroniser() -> void:
	var n := sprite.sprite_frames.get_frame_count(sprite.animation)
	sprite.frame = _rng.randi_range(0, maxi(0, n - 1))
	sprite.frame_progress = _rng.randf()
	var ec: Array = Donnees.carte.get("cadence_animations", [0.75, 1.25])
	sprite.speed_scale = _rng.randf_range(float(ec[0]), float(ec[1]))


## Hauteur de l'image de la bête (unités du monde), pour placer la buée de son souffle.
func _hauteur_image() -> float:
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0) if sprite.sprite_frames else null
	return t.get_size().y if t else 16.0


## d : sens du déplacement ou du regard (nul : on garde le sens). Un humain dont la déclaration a
## des « directions » se montre de face ou de dos (voir FabriqueSprites.vue).
var regard := Vector2.ZERO       # vers où elle regarde, même immobile (la vue 3D s'en sert)


func _animer(anim: String, d: Vector2) -> void:
	regard = d
	if not sprite.sprite_frames.has_animation(anim):
		anim = "marche" if anim == "fuite" and sprite.sprite_frames.has_animation("marche") else sprite.sprite_frames.get_animation_names()[0]
	_vue = FabriqueSprites.vue(d, _vue)
	anim = FabriqueSprites.nom(sprite, anim, _vue)
	if sprite.animation != anim:
		# changer d'allure garde la cadence propre de la bête (choisie une fois, _desynchroniser) :
		# repartir d'une image au hasard à chaque changement faisait sauter l'animation
		sprite.play(anim)
	# les feuilles des bêtes regardent vers la droite : elles avancent toujours tête la première. De face
	# ou de dos, un petit écart de côté ne retourne pas l'image.
	if absf(d.x) > (0.1 if anim.ends_with("_face") or anim.ends_with("_dos") else 0.001):
		sprite.flip_h = d.x < 0.0


## Vrai pour une bête dessinée seulement de profil (oiseaux) : montant ou descendant tout droit, elle
## glisserait de côté ou à reculons (Axel, 22/12 : « un corbeau qui marche à reculons »).
func _profil_seul() -> bool:
	return not def["sprite"].has("directions")


## Le point q ramené sur une route que la bête peut suivre tête la première, vue de profil : jamais
## plus raide que PENTE_PROFIL.
const PENTE_PROFIL := 0.8


func _route_de_profil(q: Vector2) -> Vector2:
	if not _profil_seul():
		return q
	var haut := absf(q.x - position.x) * PENTE_PROFIL
	return Vector2(q.x, position.y + clampf(q.y - position.y, -haut, haut))


# ------------------------------------------------------------------ à plusieurs
var _reseau: Array = []          # chez un invité : [position, animation, côté, visible, hauteur] vus par l'hôte
var _reseau_s := 0.0             # tant qu'il en arrive, la bête suit celle de l'hôte


func pour_reseau() -> Array:
	return [position, String(sprite.animation), sprite.flip_h, visible, _hauteur_vol, blessures, abattue]


func recevoir_position(p) -> void:
	if p is Array and p.size() == 7 and p[0] is Vector2 and p[0].is_finite() and p[1] is String and p[2] is bool \
			and p[3] is bool and p[4] is float and p[5] is int and p[6] is bool and sprite != null and not epuise and not abattue:
		_reseau = p
		_reseau_s = 1.0


func _suivre_reseau(delta: float) -> void:
	_reseau_s -= delta
	if _reseau_s <= 0.0:
		_origine = position
		_cible = position
	var but: Vector2 = _reseau[0]
	var loin := position.distance_to(but) > float(Donnees.ensemble.get("saut_u", 120.0))
	position = but if loin or not visible else position.lerp(but, 1.0 - exp(-float(Donnees.ensemble.get("souplesse", 12.0)) * 0.6 * delta))
	visible = _reseau[3]
	if blessures != _reseau[5]:
		blessures = _reseau[5]
		queue_redraw()
	_peur = "calme" if visible and _reseau[4] <= 0.0 else ("envol" if visible else "cache")
	sprite.flip_h = _reseau[2]
	if _reseau[6]:
		position = but
		_carcasse_s = float(Chasse.reglages("reaction").get("carcasse_s", 360))
		_tomber(true)
		return
	if sprite.animation != _reseau[1] and sprite.sprite_frames.has_animation(_reseau[1]):
		sprite.play(_reseau[1])
	if _hauteur_vol != _reseau[4]:
		_hauteur_vol = _reseau[4]
		sprite.offset.y = _offset_sol - round(_hauteur_vol)
		queue_redraw()


# ------------------------------------------------------------------ réactions d'une bête chassée
var _sursaut := 0.0              # elle vient d'être touchée
var _dir_coup := Vector2.RIGHT
var _aguets := 0.0               # tête levée, elle écoute
var _surprise := 0.0             # le temps qu'elle comprenne avant de détaler
var _souffle := 1.0              # 1 : fraîche ; 0 : à bout de souffle
var _sang := 0.0
var _charge: Dictionary = {}     # charge d'une bête dangereuse blessée


## Elle s'enfuit (vrai aussi chez un invité, qui ne voit que son allure).
func fuit() -> bool:
	return _peur == "fuite" or (sprite != null and _reseau_s > 0.0 and sprite.animation.begins_with("fuite"))


## Un trait planté à côté, un cri : elle détale.
func alarmer(depuis: Vector2) -> void:
	if Chasse.est_predateur(def) or abattue or _reseau_s > 0.0:
		return
	_menace = depuis
	_fuite_blessee = maxf(_fuite_blessee, Etat.temps_jeu + 1.0)


## Le coup la secoue un instant avant qu'elle ne réagisse.
func _sursauter(delta: float) -> bool:
	if _sursaut <= 0.0:
		return false
	_sursaut -= delta
	var c := Chasse.reglages("reaction")
	var part := clampf(_sursaut / maxf(0.01, float(c.get("sursaut_s", 0.2))), 0.0, 1.0)
	sprite.position = (_dir_coup * float(c.get("sursaut_px", 3)) * sin(PI * part)).round()
	sprite.modulate = Color(1.0, 0.82, 0.78, sprite.modulate.a) if _sursaut > 0.0 else Color(1, 1, 1, sprite.modulate.a)
	if _sursaut <= 0.0:
		sprite.position = Vector2.ZERO
	return true


func _guetter(h: Node2D, entendu: bool, delta: float) -> void:
	if entendu and float(h.get("allure_vue")) > 4.0:
		_aguets = float(Chasse.reglages("approche").get("aguets_s", 2.5))
	else:
		_aguets = maxf(0.0, _aguets - delta)


## Part de sa vitesse qui lui reste : une bête qui court s'essouffle.
func _essouffler(delta: float) -> float:
	var c := Chasse.reglages("souffle")
	if _peur == "fuite":
		_souffle = maxf(0.0, _souffle - delta / float(c.get("duree_s", 4.0)))
	else:
		_souffle = minf(1.0, _souffle + delta / float(c.get("recuperation_s", 12.0)))
	return lerpf(float(c.get("fatigue", 0.55)), 1.0, clampf(_souffle * 4.0, 0.0, 1.0))


## Blessée, elle laisse une piste de gouttes que l'on peut suivre.
func _perdre_du_sang(chemin: float) -> void:
	if blessures <= 0 or carte.effets == null or not carte.en_vue(position):
		return
	_sang += chemin
	if _sang >= float(Chasse.reglages("reaction").get("gouttes_px", 16)):
		_sang = 0.0
		carte.effets.emettre("gouttes", position)


## Une bête dangereuse blessée fait face, gratte le sol, puis fonce tout droit vers l'endroit où se
## tenait le chasseur : un pas de côté suffit pour l'éviter.
func _foncer(delta: float) -> bool:
	if _charge.is_empty():
		return false
	var c := Chasse.reglages("charge")
	var sur = _charge["sur"]
	if float(_charge["attente"]) > 0.0:
		if not is_instance_valid(sur):
			_charge = {}
			return false
		_charge["attente"] = float(_charge["attente"]) - delta
		_animer("idle", sur.position - position)
		sprite.position.x = roundf(sin(Etat.temps_jeu * 40.0))
		if carte.effets:
			carte.effets.pas(self, "fuite")
			if _rng.randf() < delta * 14.0:
				carte.effets.emettre("poussiere_sabots", position, position - sur.position)
		if float(_charge["attente"]) <= 0.0:
			sprite.position.x = 0.0
			_charge["dir"] = (sur.position - position).normalized()
			_charge["reste"] = float(c.get("distance_px", 120))
			_peur = "fuite"         # elle peut quitter son biome
		return true
	var pas := float(c.get("vitesse_px_s", 125)) * delta
	var dir: Vector2 = _charge["dir"]
	_animer("fuite", dir)
	if carte.effets:
		carte.effets.pas(self, "fuite")
	_charge["reste"] = float(_charge["reste"]) - pas
	var libre := _pas(dir, pas)
	for h in carte.humains():
		if is_instance_valid(h) and not (h.membre_id in _charge["touches"]) \
				and h.position.distance_to(position) <= Chasse.corps(self) + float(c.get("contact_px", 5)):
			_charge["touches"].append(h.membre_id)
			var rp: Dictionary = _charge["riposte"]
			var m := Etat.membre(h.membre_id)
			if not m.is_empty():
				Etat.dire(str(rp.get("message_touche", Langue.t("%s est blessé."))) % m["nom"])
			Chasse.bousculer(h, position)
			Etat.blesser(h.membre_id, float(rp.get("degats", 10)), str(rp.get("cause", Langue.t("une bête blessée"))))
	if not libre or float(_charge["reste"]) <= 0.0:
		_charge = {}
		_fuite_blessee = Etat.temps_jeu + float(Donnees.chasse.get("fuite_blessee_s", 2.0))
	return true


# ------------------------------------------------------------------ prédateurs
var _recul := 0.0                # le prédateur s'éloigne de _menace pendant ce temps
var _menace := Vector2.ZERO
var _proie: Node2D = null        # membre traqué (la nuit seulement)
var _guet := 0.0                 # grognement avant la charge
var _recharge := 0.0


## Prédateur, en douceur (data/carte/generation.json « predateurs ») : le jour il garde ses
## distances ; la nuit il traque qui passe à sa portée hors de la protection d'un feu, d'une
## palissade fermée ou d'une torche, grogne, charge, mord une fois puis s'éloigne. Renvoie vrai quand
## la chasse (ou le recul) dicte le mouvement.
func _chasser(pr: Dictionary, delta: float) -> bool:
	var reg: Dictionary = Donnees.carte.get("predateurs", {})
	var v := float(pr.get("vitesse_traque_px_s", 40))
	if taniere.x != INF and _garder_taniere(pr, reg, v, delta):
		return true
	# de la viande tendue, sans courir : le loup oublie d'attaquer et vient flairer
	var h0: Node2D = carte.heros
	if h0 != null and _furie <= Etat.temps_jeu and position.distance_to(h0.position) < 120.0 and Elevage.mefiance(self, h0) < 1.0:
		_lacher_proie()
		_recul = 0.0
		_animer("idle", h0.position - position)
		return true
	# un feu ou une torche tout près : il recule
	var rep: Vector2 = carte.repoussoir_proche(position)
	if rep.x != INF:
		_reculer(rep, 2.0)
	if _furie > Etat.temps_jeu and _recul <= 0.0:
		# blessé, il se retourne contre le chasseur, de jour comme de nuit
		if _proie == null and is_instance_valid(_ennemi):
			_proie = _ennemi
		if _proie != null and is_instance_valid(_proie) and not carte.est_protege(_proie.position):
			_attaquer(pr, reg, v, delta)
			return true
		_furie = -1.0
	if _recul > 0.0:
		_recul -= delta
		_perdre_du_sang(v * 0.8 * delta)
		_lacher_proie()
		var dd := _fuir(_menace, v * 0.8 * delta)
		_animer("fuite" if dd != Vector2.ZERO else "idle", dd if dd != Vector2.ZERO else _menace - position)
		if _recul <= 0.0:
			_origine = position
			_cible = position
		return true
	var nuit := Etat.est_nuit() and not Etat.creatif      # mode créatif : jamais il n'attaque
	if not nuit:
		_lacher_proie()
		# le jour : il s'écarte de l'homme qui approche, sans courir
		var h: Node2D = carte.humain_proche(position, float(reg.get("distance_jour_px", 70)))
		if h == null:
			return false
		var dd := _fuir(h.position, float(def["comportement"].get("vitesse_px_s", 12)) * 1.5 * delta)
		_animer("marche" if dd != Vector2.ZERO else "idle", dd if dd != Vector2.ZERO else h.position - position)
		return true
	var portee_vue := float(pr.get("detection_px", 70)) * float(pr.get("detection_nuit", 1.0))
	if _proie == null or not is_instance_valid(_proie) or carte.est_protege(_proie.position) \
			or position.distance_to(_proie.position) > portee_vue * 1.5:
		_lacher_proie()
		var h: Node2D = carte.humain_proche(position, portee_vue, true)
		if h == null:
			return false
		_proie = h
		_guet = float(reg.get("avertissement_s", 1.5))
		var ch: Node = Elevage.chien(carte, h.position, float(Elevage.conf("chien")["alerte_px"]))
		if ch != null:                 # le chien l'a senti venir : il aboie, on a le temps, et le fauve hésite
			_guet *= float(Elevage.conf("chien")["avertit"])
			ch.aboyer(position)
		_recharge = 0.0
		Etat.dire(pr.get("message_approche", ""))
		Etat.signaler("predateur_approche")
		Sons.moment("grogne", position, str(def["id"]))
	_attaquer(pr, reg, v, delta)
	return true


var _furie := -1.0               # blessé, il en veut au chasseur jusqu'à cet instant
var _ennemi: Node2D = null       # celui qui l'a blessé
var _aplomb := -1.0              # jusqu'à cet instant, un coup ne l'arrête plus
var _ramasse := 0.0              # il ramasse ses forces avant de bondir
var _bond := 0.0                 # temps de bond restant
var _bond_duree := 0.0
var _dir_bond := Vector2.RIGHT
var _reprise := 0.0              # il a manqué : il se reprend
var _essais := 0


## Grogne, charge, bondit vers l'endroit où était sa proie (elle peut s'écarter), mord une fois puis s'éloigne.
func _attaquer(pr: Dictionary, reg: Dictionary, v: float, delta: float) -> void:
	var vers := _proie.position - position
	if _guet > 0.0:
		# il se fige et grogne : le temps de rejoindre le feu ou de crier
		_guet -= delta
		_animer("idle", vers)
		return
	var c := Chasse.reglages("predateur")
	if _reprise > 0.0:
		_reprise -= delta       # il a manqué son bond : le temps de s'écarter ou de frapper
		_animer("idle", vers)
		return
	if _bond > 0.0:
		_bond -= delta
		var libre := _pas(_dir_bond, float(c.get("bond_vitesse_px_s", 170)) * delta)
		_animer("fuite", _dir_bond)
		sprite.position.y = -4.0 * sin(PI * clampf(_bond / maxf(0.01, _bond_duree), 0.0, 1.0))
		if position.distance_to(_proie.position) <= float(pr.get("morsure_px", 14)):
			_mordre(pr, reg)
		elif _bond <= 0.0 or not libre:
			_bond = 0.0
			sprite.position.y = 0.0
			_essais += 1
			_reprise = float(c.get("reprise_s", 0.8))
			if _essais >= int(c.get("essais", 3)):
				_reculer(_proie.position, float(reg.get("recul_apres_morsure_s", 4.0)))
		return
	if _ramasse > 0.0:
		# il vise à mi-élan : qui bouge de côté ensuite lui échappe
		var mi := float(c.get("ramasse_s", 0.35)) / 2.0
		if _ramasse > mi and _ramasse - delta <= mi:
			_dir_bond = vers.normalized() if vers != Vector2.ZERO else Vector2.RIGHT
		_ramasse -= delta
		_animer("idle", vers)
		if _ramasse <= 0.0:
			_bond_duree = (float(c.get("bond_px", 34)) + 10.0) / float(c.get("bond_vitesse_px_s", 170))
			_bond = _bond_duree
		return
	if vers.length() > float(c.get("bond_px", 34)):
		var dd := _contourner(vers.normalized(), minf(v * delta, vers.length()), true)
		_animer("fuite", dd if dd != Vector2.ZERO else vers)
		return
	_ramasse = float(c.get("ramasse_s", 0.35))


func _mordre(pr: Dictionary, reg: Dictionary) -> void:
	sprite.position.y = 0.0
	Chasse.bousculer(_proie, position)
	var m := Etat.membre(_proie.membre_id)
	if not m.is_empty():
		Etat.dire(pr.get("message_morsure", Langue.t("%s est blessé !")) % m["nom"])
	Etat.signaler(pr.get("evenement", "attaque_predateur"))
	Etat.blesser(_proie.membre_id, float(pr.get("degats", 20)) * float(reg.get("facteur_degats", 1.0)), pr.get("cause", Langue.t("un fauve")))
	# une morsure, puis il s'éloigne ; en pleine furie, il revient vite
	var recul := float(reg.get("recul_apres_morsure_s", 4.0))
	if _furie > Etat.temps_jeu:
		recul = float(Chasse.reglages("predateur").get("recul_furie_s", 2.6))
	_reculer(_proie.position, recul)


# ------------------------------------------------------------------ tanière
# La bête a deux objets, un devant sa grotte, un dans sa salle au fond ; un seul se montre à la fois :
# aux heures de sommeil elle est couchée dedans, le reste du temps elle rôde dehors.
var habitee := ""                  # une entrée de grotte : l'espèce qui y vit, ou ""
var taniere := Vector2(INF, INF)   # le seuil de sa grotte, ou sa couche dans la salle ; (INF, INF) : pas de tanière
var _dedans := false               # c'est la bête de la salle
var _dort := false                 # c'est l'heure de dormir : couchée (dedans), ou cachée au fond (dehors)
var _sortie := false               # dedans : sortie rôder, la salle est vide
var _defend := false               # il fait face à qui s'approche de sa tanière
var piste: Array = []              # où sont ses traces de pas, dehors
var _piste_vue := false
var _prevenu := false              # le joueur a été averti de cette tanière à cette visite
var _haleine := 0.0


## La bête a une tanière en p (dedans : sa couche, au fond de la grotte ; sinon le seuil) : elle y vit,
## et y dort déjà si c'est l'heure.
func loger(p: Vector2, dedans := false) -> void:
	taniere = p
	_dedans = dedans
	_origine = p
	_cible = position
	if _doit_dormir():
		_se_coucher()
	elif _dedans:
		_partir()


func _hiberne() -> bool:
	return Etat.saison().get("id", "") in def["comportement"].get("taniere", {}).get("hiberne", [])


func _doit_dormir() -> bool:
	if _hiberne():
		return true
	var h := Etat.heure()
	return def["comportement"].get("taniere", {}).get("dort", []).any(func(p): return h >= float(p[0]) and h < float(p[1]))


func _se_coucher() -> void:
	_lacher_proie()
	_defend = false
	_dort = true
	_sortie = false
	_peur = "cache"
	visible = _dedans
	selectionne = false
	position = taniere
	if _dedans and sprite.animation != "idle_couche" and sprite.sprite_frames.has_animation("idle_couche"):
		sprite.play("idle_couche")


## Elle est sortie rôder : sa salle est vide.
func _partir() -> void:
	_lacher_proie()
	_defend = false
	_dort = false
	_sortie = true
	_peur = "cache"
	visible = false
	selectionne = false
	position = taniere


func _se_lever() -> void:
	_dort = false
	_sortie = false
	_peur = "calme"
	visible = true
	position = taniere
	_cible = taniere


## La vie de la tanière (data/objets, « comportement.taniere »). Devant la grotte : la bête n'est là
## qu'à ses heures de sortie, et fait face au joueur qui s'approche de l'entrée. Dans sa salle : elle
## dort, et se dresse si l'on vient trop près (elle grogne d'abord : il a le temps de reculer), puis se
## recouche. Renvoie faux quand elle vit sa vie de prédateur ordinaire.
func _garder_taniere(pr: Dictionary, reg: Dictionary, v: float, delta: float) -> bool:
	var t: Dictionary = def["comportement"].get("taniere", {})
	if _dedans and _sortie == _doit_dormir() and not carte.en_vue(taniere) and not carte.en_vue(position):
		# on ne la voit jamais apparaître ni disparaître : elle attend d'être hors de vue
		if _sortie:
			_se_coucher()
		else:
			_partir()
	if _sortie:
		return true
	if not _dort and _furie > Etat.temps_jeu:
		_defend = false
		return false            # blessé, il ne se contente plus de garder l'entrée
	var j: Node2D = carte.joueur_proche(taniere)
	var d := taniere.distance_to(j.position) if j != null else INF
	var hiberne := _hiberne()
	_prevenir(t, j, d, hiberne)
	var abords := float(t.get("abords_hiver_px" if hiberne and _dort else "abords_px", 55))
	var intrus: bool = d < abords and not carte.est_protege(j.position)
	if _dort:
		if intrus and _dedans:
			_se_lever()
			_faire_face(t, j)
		elif not _dedans and not _doit_dormir():
			_se_lever()
		else:
			_respirer(t, delta)
		return true
	if _recul > 0.0 or carte.est_protege(position):
		_defend = false
		return false
	_origine = taniere
	if _defend:
		if _proie == null or not is_instance_valid(_proie) or carte.est_protege(_proie.position) \
				or taniere.distance_to(_proie.position) > float(t.get("poursuite_px", 90)):
			# il a reculé : la bête n'insiste pas
			_defend = false
			_lacher_proie()
		else:
			_attaquer(pr, reg, v, delta)
			return true
	if intrus and position.distance_to(taniere) < float(t.get("garde_px", 140)):
		_faire_face(t, j)
		return true
	if not _dedans and not _doit_dormir():
		return false
	_lacher_proie()
	var vers := taniere - position
	if vers.length() < 4.0 or not (carte.en_vue(position) or carte.en_vue(taniere)):
		_se_coucher()
		return true
	var pris := _contourner(vers.normalized(), minf(float(t.get("vitesse_retour_px_s", 16)) * delta, vers.length()), true)
	_animer("marche" if pris != Vector2.ZERO else "idle", pris if pris != Vector2.ZERO else vers)
	return true


func _faire_face(t: Dictionary, j: Node2D) -> void:
	_defend = true
	_proie = j
	_guet = float(t.get("avertissement_s", 2.5))
	Etat.alerter(j.membre_id, str(t.get("message_grogne", "")))
	Etat.signaler("predateur_approche")
	_animer("idle", j.position - position)


## Le danger se dit avant qu'on y soit : une petite phrase à la première approche de chaque visite.
func _prevenir(t: Dictionary, j: Node2D, d: float, hiberne: bool) -> void:
	var loin := float(t.get("prevenir_px", 120))
	if not _piste_vue and not _prevenu and j != null and d >= loin \
			and piste.any(func(q): return q.distance_to(j.position) < float(t.get("piste_px", 40))):
		_piste_vue = true
		Etat.alerter(j.membre_id, str(t.get("message_piste", "")))
		Etat.signaler("traces_ours")
	if not _prevenu and d < loin:
		_prevenu = true
		Etat.alerter(j.membre_id, str(t.get("message_dedans" if _dedans else ("message_hiver" if hiberne else "message_vue"), "")))
	elif _prevenu and d > loin * 2.0:
		_prevenu = false


## Par temps froid, l'haleine du dormeur se voit (au fond de sa salle, ou à la bouche de la grotte).
func _respirer(t: Dictionary, delta: float) -> void:
	_haleine -= delta
	if _haleine > 0.0 or carte.effets == null or not carte.en_vue(taniere):
		return
	_haleine = float(t.get("haleine_s", 3.5))
	if carte.effets.froid_a(taniere):
		carte.effets.emettre("buee", taniere, Vector2(0.4, 0), float(t.get("haleine_haut_px", 14)))


func _reculer(depuis: Vector2, duree: float) -> void:
	_menace = depuis
	_recul = maxf(_recul, duree)
	_peur = "fuite"         # il peut quitter son biome pour s'éloigner


func _lacher_proie() -> void:
	if _proie != null:
		_proie = null
		_guet = 0.0
		_ramasse = 0.0
		_bond = 0.0
		_reprise = 0.0
		_essais = 0
		if sprite and _hauteur_vol <= 0.0:
			sprite.position.y = 0.0
	if _recul <= 0.0 and _peur == "fuite":
		_peur = "calme"


# ------------------------------------------------------------------ poissons
var _regard_eau := 0


## Un poisson nage d'un point à l'autre de son eau (même nature d'eau : rivière, lac, mer), sans
## jamais en sortir (le corps entier reste dans l'eau, pas seulement son centre), et file plus vite
## quand quelqu'un s'approche de la berge.
func _nager(delta: float) -> void:
	_regard_eau -= 1
	if _regard_eau <= 0:                 # son chemin a été vérifié d'avance (plus bas) : un regard de temps en temps suffit
		_regard_eau = 20 + index % 7
		if not dans_l_eau_entier(position):
			_remettre_a_l_eau()
			return
	var aq: Dictionary = def["aquatique"]
	var v := float(aq.get("vitesse_px_s", 10))
	var h: Node2D = carte.heros
	if h != null and position.distance_to(h.position) < 30.0:
		v *= 1.8
	_pause -= delta
	if _pause > 0.0:
		return
	var vers := _cible - position
	if vers.length() < 1.5:
		_pause = _rng.randf_range(0.5, 2.5)
		var eau: int = carte.eau_a(_origine)
		for _k in 6:
			var q := _origine + Vector2(_rng.randf_range(-48, 48), _rng.randf_range(-32, 32))
			q = _route_de_profil(q)      # il file toujours tête la première, jamais de côté
			# un regard à chaque px : une pointe de terre étroite ne passe pas entre deux
			var n := maxi(1, ceili(position.distance_to(q)))
			var ok := true
			for i in range(1, n + 1):
				var r := position.lerp(q, float(i) / n)
				if carte.eau_a(r) != eau or not dans_l_eau_entier(r):
					ok = false
					break
			if ok:
				_cible = q
				break
		return
	var pas := vers.normalized() * minf(v * delta, vers.length())
	if _regard_eau % 5 == 0 and not dans_l_eau_entier(position + pas):
		_cible = position      # la rive, à un pixel près : il change de route
		return
	position += pas
	if absf(pas.x) > 0.001:
		sprite.flip_h = pas.x < 0.0


## Un poisson trouvé hors de l'eau, d'où qu'il vienne, retourne dans l'eau la plus proche ; s'il n'y en
## a pas autour, il disparaît.
func _remettre_a_l_eau() -> void:
	for rayon in range(4, 100, 4):
		for k in 16:
			var q := _origine + Vector2.RIGHT.rotated(TAU * k / 16.0) * rayon
			if dans_l_eau_entier(q):
				position = q
				_origine = q
				_cible = q
				return
	visible = false
	selectionne = false
	set_process(false)


## Vrai si le dessin entier de ce poisson, posé en p, tient dans l'eau : museau, queue, dos et ventre.
func dans_l_eau_entier(p: Vector2) -> bool:
	var t := FabriqueSprites.taille(def["sprite"])
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0, -1), Vector2.ZERO]:
		if carte.eau_a(p + c * t) == 0:
			return false
	return true


# ------------------------------------------------------------------ outil requis
## L'outil qu'il faudrait tenir pour agir sur cet objet quand rien d'utile n'est en main, ou "" :
## son icône s'affiche au-dessus de l'objet visé (le plus simple des outils qui conviennent).
func outil_manquant() -> String:
	if Elevage.nourrissable(self) or Defrichage.vise(self) or epuise or abattue or not est_interactif() or Chasse.est_predateur(def):
		return ""
	var req_t: Dictionary = def.get("requiert", {})
	if req_t.has("technologie") and not (Technologies.etat(req_t["technologie"]) in req_t["etats"]):
		return ""
	if def.has("minage"):
		var outils: Array = Minage.outils_de(def)
		if Minage.outil(true, def).is_empty() and not outils.is_empty():
			return str(outils[-1]["ressource"])
		return ""
	var req: Dictionary = def.get("requiert", {})
	if req.has("outil") and not Etat.est_en_main(req["outil"]) and Etat.en_main_pour(str(def.get("action", ""))) == "":
		return str(req["outil"])
	if def.has("chasse"):
		if Chasse.arme(def) != "":
			return ""
		var trait_ := Chasse.munition_manquante(def)
		return trait_ if trait_ != "" else str(Chasse.taille(def).get("arme_montree", ""))
	var go: Dictionary = Donnees.inventaire.get("gestes_outilles", {}).get(str(def.get("action", "")), {})
	if not go.is_empty() and Etat.en_main_pour(str(def.get("action", ""))) == "":
		return str(go.get("outil_montre", ""))
	return ""


# ------------------------------------------------------------------ dessin
func _set_selectionne(v: bool) -> void:
	selectionne = v
	if sprite:
		# lueur de sélection : l'objet visé s'éclaircit
		sprite.self_modulate = Color(1.3, 1.25, 1.1) if v else Color.WHITE
	if Defrichage.souche(self):
		Defrichage.eclairer(self, v)
	if _clarte != null:
		_clarte.self_modulate = Color(1.3, 1.25, 1.1) if v else Color.WHITE
	queue_redraw()
	if v and _symbole == null and def.has("entaille") and sprite != null:
		_symbole = Node2D.new()
		_symbole.position = Vector2(float(def["entaille"].get("marque", {}).get("x", 0)), -44)
		_symbole.draw.connect(_dessiner_prochain_geste)
		add_child(_symbole)


## Ombre au sol, ellipse pixelisée sous le pied ; anneau sous l'objet visé.
func _draw() -> void:
	if sprite == null or _clarte != null or def.has("aquatique") or not _pieces.is_empty() or (def.get("sans_ombre", false) and not selectionne and _hauteur_vol <= 0.0):
		return
	var l := clampf(_largeur * 0.32, 4.0, 30.0)
	if _hauteur_vol > 0.0:
		l = maxf(2.0, l * (1.0 - 0.5 * _hauteur_vol / 60.0))     # l'ombre rapetisse en vol
	var hh := maxf(2.0, round(l * 0.35))
	var ombre := Donnees.couleur("nuit_1")
	ombre.a = 0.28
	if est_bati():      # l'anneau de sélection garde la largeur du bâtiment
		l = round(_largeur * 0.43)
		hh = maxf(3.0, round(l * 0.25))
	var pts := PackedVector2Array()
	for k in 16:
		var ang := TAU * k / 16.0
		pts.append(Vector2(round(cos(ang) * l), round(sin(ang) * hh - 1)))
	if not est_bati() and not dans_la_crue:
		draw_colored_polygon(pts, ombre)
	if a_dire():
		dessiner_signes(self, _haut_dessin())
	if _symbole != null:
		_symbole.queue_redraw()
	if selectionne:
		var c := Donnees.couleur("sable_3")
		for k in 16:
			if k % 2 == 0:
				draw_line(pts[k] * 1.25, pts[(k + 1) % 16] * 1.25, c, 1.0)


## Y a-t-il quelque chose à montrer au-dessus : cœurs d'une bête qu'on nourrit, sa vigueur, l'outil qu'il faut ?
func a_dire() -> bool:
	return selectionne or confiance > 0 or blessures > 0


## Ce qui se montre au-dessus, le bas du signe à la hauteur haut de l'élément sur (la vue en 3D les pose à l'écran).
func dessiner_signes(sur: CanvasItem, haut: float) -> void:
	if confiance > 0 or selectionne and Elevage.nourrissable(self):
		_dessiner_confiance(sur, haut)
	elif def.has("chasse") and (selectionne or blessures > 0):
		_dessiner_chasse(sur, haut)
	if selectionne:
		_dessiner_outil_manquant(sur, haut)


func _creer_lumiere(l: Dictionary) -> void:
	_lumiere = Lueur.creer(l)
	_lumiere.position = Vector2(0, -8)
	_energie = _lumiere.energy
	_lueur = float(l.get("scintillement", 0.0))
	add_child(_lumiere)


# ------------------------------------------------------------------ flammes (data/flammes.json)
var _flammes: Array = []        # [{vive: sprite, faible: sprite ou null, sous: part de vie}]
var _devant: AnimatedSprite2D = null
var _vie_max := -1.0
var _energie := 1.0
var _lueur := 0.0
var _t_lueur := 0.0
var _brule := 0.0               # arbre frappé par la foudre : temps de feu restant
var _incendie: Dictionary = {}
var dans_la_crue := false       # le pied sous l'eau (scripts/crue.gd) : plus d'ombre au sol


static var _brille: CanvasItemMaterial = null


static func sprite_flamme(type: String) -> AnimatedSprite2D:
	var t: Dictionary = Donnees.flammes.get("types", {}).get(type, {})
	if t.is_empty():
		push_warning("Flamme inconnue : " + type)
		return null
	var s := FabriqueSprites.creer({"feuille": t["feuille"], "cadre": t["cadre"],
		"animations": {"flammes": {"ligne": 0, "frames": int(t.get("frames", 1)), "fps": float(t.get("fps", 8))}}})
	if t.get("a_la_lumiere", false):       # une fumée d'usine, elle, suit la lumière du jour
		return s
	# une flamme brille d'elle-même : la nuit ne l'assombrit pas
	if _brille == null:
		_brille = CanvasItemMaterial.new()
		_brille.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	s.material = _brille
	return s


func _ajouter_flamme(type: String, p: Vector2, faible: Dictionary = {}) -> void:
	var s := sprite_flamme(type)
	if s == null:
		return
	s.position = p
	s.frame = _rng.randi_range(0, s.sprite_frames.get_frame_count("flammes") - 1)
	add_child(s)
	var f: AnimatedSprite2D = null
	if not faible.is_empty():
		f = sprite_flamme(str(faible.get("type", "")))
		if f:
			f.position = p
			f.visible = false
			f.frame = s.frame
			add_child(f)
	_flammes.append({"vive": s, "faible": f, "sous": float(faible.get("sous", 0.0))})
	if _devant:
		move_child(_devant, -1)     # les pierres du premier rang restent devant les flammes


## Flammes déclarées par l'objet (« flammes » : type et pied de chaque flamme) et couche de devant
## (« sprite_devant ») : le x suit le retournement de l'image.
func _poser_flammes() -> void:
	if def.has("sprite_devant"):
		_devant = FabriqueSprites.creer({"feuille": def["sprite_devant"], "cadre": def["sprite"]["cadre"],
			"animations": {"statique": {"ligne": 0, "frames": 1, "fps": 1}}}, true)
		_devant.flip_h = sprite.flip_h
		add_child(_devant)
	var sens := -1.0 if sprite.flip_h else 1.0
	for fl in def.get("flammes", []):
		_ajouter_flamme(str(fl["type"]), Vector2(float(fl.get("x", 0)) * sens, float(fl.get("y", 0))), fl.get("faible", {}))
	_vie_max = vie


## Un feu qui s'épuise baisse : sous la part de vie « sous », la flamme faible prend la place de la vive.
func _maj_flammes() -> void:
	if _vie_max <= 0.0:
		return
	var part := vie / _vie_max
	for f in _flammes:
		if f["faible"] != null:
			var bas: bool = part < float(f["sous"])
			f["vive"].visible = not bas
			f["faible"].visible = bas


## Abri qu'offre l'objet en ce moment (feu, grotte, hutte… ; un arbre en feu chauffe fort).
func abri() -> Dictionary:
	if _brule > 0.0:
		return _incendie.get("abri", {})
	if epuise or eteint:
		return {}
	return def.get("abri", {})


## Ce que devient un feu mort (« fin_de_vie.eteint » : nom, feuille, coût, durée et évènement pour le
## rallumer), ou {} s'il s'efface. Règle d'Axel du 22/12 : un foyer de pierre ne disparaît jamais.
func _si_eteint() -> Dictionary:
	return def.get("fin_de_vie", {}).get("eteint", {})


func cout_action() -> Dictionary:
	return _si_eteint().get("cout", {}) if eteint else def.get("cout", {})


func nom_affiche() -> String:
	if abattue:
		return Langue.t("%s, à dépecer") % str(def.get("nom", ""))
	return str(_si_eteint().get("nom", def.get("nom", ""))) if eteint else str(def.get("nom", ""))


func _eteindre() -> void:
	vie = 0.0
	eteint = true
	_maj_eteint()


## Le feu repart dans ses pierres, pour une vie entière.
func rallumer() -> void:
	vie = float(def.get("duree_vie_s", 0.0)) * Technologies.modificateur(def.get("modificateur_duree", ""))
	_vie_max = vie
	eteint = false
	_maj_eteint()


## Accorde l'image, les flammes et la lumière à l'état du foyer.
var _images_vives: SpriteFrames = null

func _maj_eteint() -> void:
	if sprite and _si_eteint().has("feuille"):
		if _images_vives == null:
			_images_vives = sprite.sprite_frames
		if eteint:
			var s: Dictionary = def["sprite"].duplicate()
			s["feuille"] = _si_eteint()["feuille"]
			var froid := FabriqueSprites.creer(s, true)
			sprite.sprite_frames = froid.sprite_frames
			froid.free()
		else:
			sprite.sprite_frames = _images_vives
		sprite.play(sprite.sprite_frames.get_animation_names()[0])
	if _devant:
		_devant.visible = not eteint
	for f in _flammes:
		f["vive"].visible = not eteint
		if f["faible"] != null:
			f["faible"].visible = false
	if not eteint:
		_maj_flammes()
	if _lumiere:
		_lumiere.visible = not eteint
	_revoir_traitement()
	queue_redraw()


func en_feu() -> bool:
	return _brule > 0.0


## Avancée de l'incendie, de 0 (il prend) à 1 (tout est consumé).
func part_brulee() -> float:
	return clampf(1.0 - _brule / float(_incendie.get("duree_s", 40.0)), 0.0, 1.0) if _brule > 0.0 else 0.0


## Un bâtiment consumé : ce qui rendait son contenu (Interieurs.vider) ne garde que ce qui résiste au feu.
func calcine() -> Dictionary:
	return _incendie if _consume else {}


var _consume := false


## Vaut pour un arbre et pour un bâtiment (« incendie_batiment » : il disparaît à la fin). reste : le
## temps de feu qu'il lui reste, en reprenant une partie. La foudre embrase l'arbre (data/flammes.json « incendie_arbre ») : le feu est tiré de l'image de
## l'arbre lui-même (scripts/incendie.gd : braise dans le bois et le feuillage, flammes qui montent
## de son contour) et le gagne en plusieurs étapes ; lumière qui vacille, forte chaleur ; au bout,
## souche calcinée et braises où prendre le feu.
func embraser(conf: Dictionary, reste := -1.0) -> void:
	if _brule > 0.0 or epuise or sprite == null:
		return
	_incendie = conf.merged(conf.get("en_3d", {}), true) if carte.en_3d() else conf
	_brule = float(conf.get("duree_s", 40.0)) if reste < 0.0 else reste
	carte.embrases[self] = true
	self.selectionne = false
	var u := _rect_dessine()
	if conf.has("lumiere") and _lumiere == null:
		_creer_lumiere(conf["lumiere"])
		_lumiere.position = Vector2(0, round(u.get_center().y))
	var img: Image = null if carte.sans_dessin else _image_arbre()      # en 3D, les flammes sont celles de la vue (incendie_3d.gd)
	if img:
		var c := FabriqueSprites.taille(def["sprite"])
		var marge := int(conf.get("marge", 24))
		_feu_arbre = AnimatedSprite2D.new()
		_feu_arbre.sprite_frames = SpriteFrames.new()
		_feu_arbre.sprite_frames.remove_animation("default")
		_feu_arbre.centered = false
		_feu_arbre.offset = Vector2(-c.x / 2.0, -c.y - float(marge) / Donnees.ECHELLE_ART).round()
		_feu_arbre.flip_h = sprite.flip_h
		add_child(_feu_arbre)
		_constructeur = Incendie.new(self, float(conf.get("budget_ms", 3.0)))
		_constructeur.construire(img, hash([Etat.graine, "incendie", cle, def.get("id", ""), position]), conf, Incendie.couleurs(), _etape_prete)
	_revoir_traitement()


var _feu_arbre: AnimatedSprite2D = null
var _constructeur: Incendie = null


## Image de l'arbre telle qu'elle est dessinée (résolution d'art, sans retournement).
func _image_arbre() -> Image:
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if not (t is AtlasTexture) or t.atlas == null:
		return null
	var tout := Donnees.image_de(t.atlas)
	if tout == null:
		return null
	var e := float(tout.get_width()) / float(t.atlas.get_width())
	var r: Rect2 = t.region
	var img := tout.get_region(Rect2i(roundi(r.position.x * e), roundi(r.position.y * e), roundi(r.size.x * e), roundi(r.size.y * e)))
	img.convert(Image.FORMAT_RGBA8)
	return img


## Une étape du feu est prête : ses images deviennent une animation, jouée quand l'incendie y arrive.
func _etape_prete(rang: int, images: Array) -> void:
	if _feu_arbre == null or not is_instance_valid(_feu_arbre):
		return
	Incendie.ajouter_etape(_feu_arbre.sprite_frames, rang, images, float(_incendie.get("fps", 10)))
	_maj_etape()


## Le feu gagne l'arbre : l'étape jouée suit la part de l'incendie écoulée (« debut_etapes »).
func _maj_etape() -> void:
	if _feu_arbre != null:
		Incendie.jouer_etape(_feu_arbre, _incendie, part_brulee())


## Partie dessinée de l'image (sans le vide du cadre), en unités du monde depuis le pied.
func _rect_dessine() -> Rect2:
	var c := FabriqueSprites.taille(def["sprite"])
	var r := Rect2(-c.x / 2.0, -c.y, c.x, c.y)
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var img: Image = null if t == null else Donnees.image_de(t.atlas).get_region(t.region) if t is AtlasTexture and t.atlas else t.get_image()
	if img:
		var u := img.get_used_rect()
		var e := float(t.get_height()) / float(img.get_height())
		r = Rect2(-c.x / 2.0 + u.position.x * e, -c.y + u.position.y * e, u.size.x * e, u.size.y * e)
	return r


func _bruler(delta: float) -> void:
	var m := Etat.meteo(carte.biome_climat_a(position))
	var usure := lerpf(1.0, float(m.get("usure_feu", 1.0)), float(m.get("force", 0.0)))
	_brule -= delta * usure
	if _brule > 0.0:
		# le feuillage noircit à mesure que l'arbre se consume
		var part := 1.0 - _brule / float(_incendie.get("duree_s", 40.0))
		var sombre := Donnees.couleur("brun_2").lerp(Color.WHITE, 0.25)
		sprite.modulate = Color.WHITE.lerp(sombre, part * float(_incendie.get("noircir", 0.0)))
		_maj_etape()
		return
	if carte.places.has(self):
		_s_effondrer()
		return
	_brule = 0.0
	for f in _flammes:
		for cle_f in ["vive", "faible"]:
			if f[cle_f] != null:
				f[cle_f].queue_free()
	_flammes.clear()
	if _constructeur:
		_constructeur.abandon = true
		_constructeur = null
	if _feu_arbre:
		_feu_arbre.queue_free()
		_feu_arbre = null
	if _lumiere and not def.has("lumiere"):
		_lumiere.queue_free()
		_lumiere = null
	# l'arbre s'est consumé : souche calcinée, braises à son pied (où l'on peut prendre le feu)
	epuise = true
	visible = false
	var ep: Dictionary = def.get("epuisement", {})
	if ep.has("repousse_s"):
		repousse_restante = float(ep["repousse_s"])
	if str(_incendie.get("trace", "")) != "" and carte.traces:
		carte.traces.ajouter(str(_incendie["trace"]), position.x, 0.0, position.y)
	var braises := str(_incendie.get("braises", ""))
	if braises != "":
		var la: Node = carte.objet_place_proche(braises, position, 40.0)
		if la == null:
			# un arbre de la rive peut tomber en cendres les pieds dans l'eau : ses braises restent au sec
			var sec: Vector2 = carte.au_sec(position + Vector2(0, 2), 48.0)
			if sec != Vector2.INF:
				carte.placer_objet(braises, sec)
		elif la.eteint:
			la.rallumer()
	if _incendie.has("message_fin"):
		Etat.dire(str(_incendie["message_fin"]))
	if not Etat.invite and not Repousse.regle(def).is_empty():
		carte.repousse.partir(self)
	carte.noter_etat(self)
	_revoir_traitement()


## Le bâtiment s'effondre : il ne reste que des cendres. Chez un invité, il part quand l'hôte le dit.
func _s_effondrer() -> void:
	if Etat.invite:
		_brule = 0.01
		return
	_consume = true
	if _incendie.has("trace") and carte.traces:
		for d in _incendie.get("tas", [[0, 0]]):      # répartis sur tout ce que couvrait le bâtiment
			carte.traces.ajouter(str(_incendie["trace"]), position.x + float(d[0]) * _largeur, 0.0, position.y + float(d[1]) * _largeur)
	carte.retirer_objet(self)


var _pieces: Array = []          # clôture : ses images, posées à part (scripts/enceinte.gd)
var _zone_peinte := Rect2()      # ce qu'elles couvrent, depuis le pied


## Habille une clôture selon ses voisines : images = [[{"texture", "pied"}, décalage au sol]], la première
## à la place du dessin de l'objet.
func vetir_cloture(images: Array, plan: bool) -> void:
	for x in _pieces:
		x.queue_free()
	_pieces = []
	if sprite:
		sprite.visible = false
	y_sort_enabled = true
	_zone_peinte = Rect2()
	for im in images:
		var t: Texture2D = im[0]["texture"]
		var s := Sprite2D.new()
		s.centered = false
		s.texture = t
		s.offset = -im[0]["pied"]
		s.position = im[1]
		s.use_parent_material = not plan
		add_child(s)
		_pieces.append(s)
		var r := Rect2(s.position + s.offset, t.get_size())
		_zone_peinte = r if _zone_peinte.size == Vector2.ZERO else _zone_peinte.merge(r)
	_largeur = maxf(_zone_peinte.size.x, 30.0)
	if plan:
		_plan = _pieces[0]
		if has_meta("assise"):      # un plan de clôture n'a ni terre battue ni sentier
			for n in get_children():
				if n is Sprite2D and not (n in _pieces):
					n.queue_free()
			remove_meta("assise")
			carte._sentiers_a_refaire()
	queue_redraw()


func _montrer_plan(t: Texture2D) -> void:
	if t == null:
		return
	_plan.texture = t
	var tp := t.get_size()
	_plan.offset = Vector2(-int(tp.x) / 2, -tp.y)
	_largeur = tp.x


## Plan fantôme du camp : le bâtiment à venir, pâle, et ce qui est déjà déposé en couleurs
## pleines (camp.texture_plan). Le dessin du chantier lui-même est caché.
func maj_plan() -> void:
	if chantier.is_empty() or carte == null or carte.camp == null:
		return
	var r: Dictionary = carte.camp.recette(str(chantier.get("recette", "")))
	if not Enceinte.cloture_de(r).is_empty():
		carte.enceinte.a_refaire()      # il se dessine avec ses voisines
		carte.canaux.a_refaire()
		return
	var d: Dictionary = carte.camp.depose(self)
	if chantier.has("pont"):
		var premier := _tablier == null
		maj_pont()
		_tablier.montrer(r, carte.camp.montage(r, d), premier)
		return
	var neuf := _plan == null
	if neuf:
		_plan = Sprite2D.new()
		_plan.centered = false
		add_child(_plan)
		if sprite:
			sprite.visible = false
	if _montage and _montage.is_valid():
		_montage.kill()
	# les pièces d'une même poignée arrivent l'une après l'autre
	var etapes := [d]
	if not neuf:
		etapes = []
		var vu: Dictionary = _depose_vu.duplicate()
		for q in carte.camp.pieces(r):
			var id := str(q["ressource"])
			if int(vu.get(id, 0)) < int(d.get(id, 0)):
				vu[id] = int(vu.get(id, 0)) + 1
				etapes.append(vu.duplicate())
		if etapes.is_empty():
			etapes = [d]
	_depose_vu = d.duplicate()
	_montrer_plan(carte.camp.texture_plan(r, etapes[0]))
	if etapes.size() > 1:
		_montage = create_tween()
		for i in range(1, etapes.size()):
			_montage.tween_interval(float(Donnees.camp.get("plan", {}).get("pose_s", 0.16)))
			_montage.tween_callback(func(): _montrer_plan(carte.camp.texture_plan(r, etapes[i])))
	queue_redraw()


## Le pont que porte cet objet, tendu d'une rive à l'autre ; le dessin du menu ne se voit pas ici.
func maj_pont() -> void:
	var l := Pont.du(self)
	if l.is_empty():
		return
	if _tablier == null:
		_tablier = Pont.new()
		add_child(_tablier)
	if sprite:
		sprite.visible = false
	_tablier.tendre(l[0], l[1], position)
	if not pont.is_empty():
		carte.maj_ponts()


## L'objet a-t-il changé depuis sa naissance ? Sinon son état n'a pas à être gardé (carte.noter_etat).
func a_change() -> bool:
	return epuise or abattue or usages > 0 or entaille_a >= 0.0 or repousse_restante > 0.0 or vie > 0.0 or restes > 0 or not chantier.is_empty()


## La même question, pour un état déjà écrit dans une sauvegarde.
static func etat_change(d: Dictionary) -> bool:
	return d.get("epuise", false) or d.get("abattue", false) or int(d.get("usages", 0)) > 0 or float(d.get("entaille_a", -1.0)) >= 0.0 or float(d.get("repousse", 0.0)) > 0.0 \
		or float(d.get("vie", -1.0)) > 0.0 or int(d.get("restes", 0)) > 0 or not d.get("chantier", {}).is_empty()


func vers_dict() -> Dictionary:
	var d := {"usages": usages, "epuise": epuise, "repousse": repousse_restante, "restes": restes, "vie": vie}
	if tour != 0.0:
		d["tour"] = tour
	if eteint:
		d["eteint"] = true
	if abattue and not epuise:
		d["abattue"] = {"butin": _butin.duplicate(), "s": _carcasse_s, "x": position.x, "y": position.y, "gauche": sprite != null and sprite.flip_h}
	if not chantier.is_empty():
		d["chantier"] = chantier.duplicate()
	if entaille_a >= 0.0:
		d["entaille_a"] = entaille_a
	if not contenu.is_empty():
		d["contenu"] = contenu.duplicate()
		if not garde.is_empty():
			d["garde"] = garde.duplicate(true)
	if not minage_reste.is_empty():
		d["minage_reste"] = minage_reste.duplicate()
	if not suivi.is_empty():
		d["suivi"] = suivi.duplicate(true)
	if piece >= 0:
		d["piece"] = piece
	if not pont.is_empty():
		d["pont"] = pont.duplicate()
	if _brule > 0.0 and carte.places.has(self):
		d["brule"] = {"feu": Donnees.flammes.find_key(_incendie), "s": _brule}
	return d


func depuis_dict(d: Dictionary) -> void:
	usages = int(d.get("usages", 0))
	repousse_restante = float(d.get("repousse", 0.0))
	restes = int(d.get("restes", 0))
	if def.has("ouvert") and usages >= int(def["ouvert"]["apres_usages"]):
		_ouvrir_mine()
	elif def.has("minage") and sprite != null:
		Minage.apparence(self)
	vie = float(d.get("vie", vie))
	entaille_a = float(d.get("entaille_a", -1.0))
	maj_marque()
	if bool(d.get("eteint", false)) != eteint:
		eteint = not eteint
		_maj_eteint()
	chantier = d.get("chantier", {}).duplicate(true)
	minage_reste = d.get("minage_reste", {}).duplicate()
	if d.get("suivi", {}) != suivi:
		suivi = d.get("suivi", {}).duplicate(true)
		Ecuries.montrer(self)
	piece = int(d.get("piece", -1))
	pont = d.get("pont", []).duplicate()
	tour = float(d.get("tour", 0.0))
	if not pont.is_empty():
		maj_pont()
	contenu.clear()
	for id in d.get("contenu", {}):
		contenu[str(id)] = int(d["contenu"][id])
	garde = Conservation.relire(d.get("garde", {}))
	maj_ratelier()
	if d.has("brule") and _brule <= 0.0:
		embraser.call_deferred(Donnees.flammes.get(str(d["brule"]["feu"]), {}), float(d["brule"]["s"]))
	if not chantier.is_empty():
		maj_plan.call_deferred()
	_revoir_traitement()
	if d.get("abattue") is Dictionary and not d.get("epuise", false):
		var ab: Dictionary = d["abattue"]
		position = Vector2(float(ab["x"]), float(ab["y"]))
		_carcasse_s = float(ab["s"])
		for id in ab["butin"]:
			_butin[str(id)] = int(ab["butin"][id])
		if sprite:
			sprite.flip_h = bool(ab.get("gauche", false))
		_tomber(false)
	if d.get("epuise", false):
		epuise = true
		var ep: Dictionary = def.get("epuisement", {})
		if ep.has("animation_epuise") and sprite and sprite.sprite_frames.has_animation(ep["animation_epuise"]):
			sprite.play(ep["animation_epuise"])
		elif not def.has("galerie"):
			visible = false


## Haut de la partie dessinée de l'image (le cadre a souvent du vide en haut), retenu par dessin :
## relire l'image à chaque trait coûterait cher.
static var _hauts: Dictionary = {}


func _haut_dessin() -> float:
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	var cle_h := str(def["sprite"].get("feuille", def.get("id", ""))) + "/" + str(sprite.animation)
	if _hauts.has(cle_h):
		return _hauts[cle_h]
	var h: float = -FabriqueSprites.taille(def["sprite"]).y
	if t is AtlasTexture and t.atlas:
		# les feuilles sont dessinées plus fin que leur taille dans le monde (Donnees.ECHELLE_ART)
		var img := Donnees.image_de(t.atlas)
		var k := float(img.get_width()) / float(t.atlas.get_width()) if img else 1.0
		if img:
			var u := img.get_region(Rect2i(Rect2(t.region.position * k, t.region.size * k))).get_used_rect()
			h += u.position.y / k
	elif t:
		var img := t.get_image()
		if img:
			h += img.get_used_rect().position.y * float(t.get_height()) / float(img.get_height())
	_hauts[cle_h] = h
	return h


## Au-dessus d'une bête, sans texte : la vigueur qui lui reste une fois touchée, et, pour une bête
## qui se chasse en groupe, une silhouette par chasseur qu'il faut (pâle tant qu'il n'est pas là).
func _dessiner_chasse(sur: CanvasItem, haut: float) -> void:
	if epuise or abattue:
		return
	var y := haut - 6.0
	if blessures > 0:
		var l := 20.0
		var part := clampf(1.0 - float(blessures) / Chasse.robustesse(def), 0.0, 1.0)
		sur.draw_rect(Rect2(-l / 2 - 1, y - 1, l + 2, 4), Donnees.couleur("nuit_1"))
		sur.draw_rect(Rect2(-l / 2, y, l, 2), Donnees.couleur("terre_1"))
		sur.draw_rect(Rect2(-l / 2, y, maxf(1.0, round(l * part)), 2), Donnees.couleur("sable_3"))
	var n := Chasse.chasseurs_requis(def)
	if not selectionne or n < 2 or outil_manquant() != "":
		return
	var tex: Texture2D = Donnees.texture("ui/chasseur.png")
	var la := Chasse.chasseurs(self).size()
	for i in n:
		sur.draw_texture_rect(tex, Rect2(-n * 5.0 + i * 10.0, y - 14.0, 10, 12), false,
			Color.WHITE if i < la else Color(1, 1, 1, 0.35))


## Bête qu'on apprivoise : un cœur par bouchée, plein une fois mangée.
func _dessiner_confiance(sur: CanvasItem, haut: float) -> void:
	if epuise or abattue:
		return
	var n := int(Elevage.espece(def)["repas"])
	var coeur: Texture2D = Donnees.texture("ui/coeur.png")
	var y := roundf(haut - 11.0)
	for i in n:
		sur.draw_texture_rect(coeur, Rect2(roundf((i - n / 2.0) * 9.0), y, 10, 10), false, Color.WHITE if i < confiance else Color(0.3, 0.24, 0.24))


## Icône de l'outil requis, sur une pastille de peau, au-dessus de l'objet visé.
func _dessiner_outil_manquant(sur: CanvasItem, haut: float) -> void:
	var id := outil_manquant()
	if id == "":
		return
	var chemin := Donnees.icone_ressource(id)
	if chemin == "":
		return
	var tex: Texture2D = Donnees.texture(chemin)
	if tex == null:
		return
	_pastille(sur, tex, Vector2(0, haut - 10.0))
	if Donnees.lisse:                       # il faut cet outil : le même signe que dans les fenêtres
		sur.draw_texture_rect(Donnees.texture("ui/empeche.png"), Rect2(2.5, haut - 8.5, 7, 7), false)


## Une icône sur sa pastille de peau, centrée en c, dessinée sur l'élément sur.
static func _pastille(sur: CanvasItem, tex: Texture2D, c: Vector2) -> void:
	var fond := Donnees.couleur("terre_1")
	fond.a = 0.85
	sur.draw_circle(c, 8.0, fond)
	sur.draw_arc(c, 8.0, 0.0, TAU, 20, Donnees.couleur("terre_3"), 1.0)
	sur.draw_texture_rect(tex, Rect2(c - Vector2(6, 6), Vector2(12, 12)), false)


## Arbre à résine visé, outil prêt : contre le tronc, ce que donnera le prochain geste (la résine
## d'abord, puis le bois quand on l'abattrait), pour ne pas couper un pin sans le vouloir.
func _dessiner_prochain_geste(sur: CanvasItem = _symbole) -> void:
	if not selectionne or epuise or not verifier()["ok"]:
		return
	var donne: Dictionary = def["entaille"]["ressource"] if entaillable() else def.get("ressource", {})
	if donne.is_empty() or Donnees.icone_ressource(str(donne.keys()[0])) == "":
		return
	_pastille(sur, Donnees.texture(Donnees.icone_ressource(str(donne.keys()[0]))), Vector2.ZERO)
