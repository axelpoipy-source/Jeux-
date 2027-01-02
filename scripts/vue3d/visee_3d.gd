extends RefCounted
## Ce que vise le point au centre de l'écran, et ce qu'on en fait (Axel, 2 janvier : « retire le fait que le jeu
## présélectionne ce avec quoi on interagit, prends une touche pour interagir, et clic gauche avec un outil interagit avec
## l'endroit où notre point au centre de l'écran vise »). Rien n'est jamais choisi à la place du joueur : pas de chose « la
## plus proche », pas de marche toute seule vers elle. La touche « agir » se sert de ce qu'on vise ; le clic gauche y porte
## l'outil qu'on tient, ou donne un coup dans le vide. Réglages : data/vue3d.json « yeux » « visee ».

var vue: Node3D
var _tenu_s := 0.0
var _tient := ""                       # ce que le joueur garde enfoncé : "main", "outil" ou ""
var _plein_dit := false
var _vu: Dictionary = {}               # la dernière visée du milieu de l'écran
var _vu_image := -1
var _formes: Dictionary = {}           # modèle -> son moule : [espace, corps, forme]


func conf() -> Dictionary:
	return vue.conf["yeux"]["visee"]


func milieu() -> Vector2:
	return vue.get_viewport().get_visible_rect().size / 2.0


# ------------------------------------------------------------------ ce qu'on vise
## Ce que montre le milieu de l'écran, calculé une fois par image au plus : {"quoi" : "objet", "gens", "membre" ou "", "o",
## "m" : à combien de mètres, "sol" : le point du sol derrière, "pres" : à portée de main, "muet" : ce qui ne donne rien}.
func vu() -> Dictionary:
	if _vu_image != Engine.get_process_frames() or not _vu.is_empty() and _vu["o"] != null and not is_instance_valid(_vu["o"]):
		_vu_image = Engine.get_process_frames()
		_vu = viser(milieu())
	return _vu


## La chose visée et à portée de main, ou null.
func cible() -> Node:
	var v := vu()
	return v["o"] if v["quoi"] == "objet" and v["pres"] else null


func viser(q: Vector2) -> Dictionary:
	var carte: Node = vue.carte
	var h: Node2D = vue.partie.humain
	var cam: Camera3D = vue.camera
	var de := cam.project_ray_origin(q)
	var dir := cam.project_ray_normal(q)
	var sol: Vector2 = vue.vers_monde(q)
	var fond: float = de.distance_to(vue.vers3(sol)) + 0.35      # ce qui est derrière une butte ne se vise pas
	var res := {"quoi": "", "o": null, "m": fond, "sol": sol, "pres": false, "muet": null}
	var mur := fond
	var muet_m := INF
	var a: Vector2 = _plan(de)
	var d2 := Vector2(dir.x, dir.z).normalized()
	var monture := [res, 9]            # 0 : on la vise ; 1 : herbe et fleurs ; 2 : la ramure, faute de mieux
	for o in carte.autour(h.position, float(conf()["loin_u"])):
		if not is_instance_valid(o) or not ("def" in o) or not o.offert():
			continue
		# d'abord au plus simple : est-il seulement dans cette direction ?
		var r: Vector2 = o.position - a
		var large: float = maxf(o.emprise(), 26.0) + 18.0
		if r.dot(d2) < -large or absf(r.cross(d2)) > large:
			continue
		var t: Array = _touche(o, de, dir)
		if t[0] > mur:
			continue
		if not o.est_interactif():
			if t[1] == 0 and (o.rayon_solide > 0.0 or o.est_bati()):
				mur = t[0]              # il cache ce qui est derrière
			if t[0] < muet_m and t[1] < 2 and o.has_method("pourquoi_rien") and o.pourquoi_rien() != "":
				muet_m = t[0]
				res["muet"] = o
			continue
		var k: int = 1 if t[1] == 0 and o.def.get("a_defaut", false) and not Defrichage.vise(o) else t[1]
		_garder(monture, k, t[0], "objet", o)
	for v in carte.humains():
		if is_instance_valid(v) and v != h and v.visible and not Etat.diriges.has(int(v.membre_id)):
			_garder(monture, 0, _boite(v, de, dir, Vector3(0.62, 1.8, 0.62)), "membre", v)
	if carte.ames != null and not Etat.invite:
		for f in carte.ames.corps.values():
			if f.ame.genre == "membre" or not is_instance_valid(f.n) or not f.n.visible or f.n.position.distance_squared_to(h.position) > 40000.0:
				continue
			if "def" in f.n and f.n.def.get("action", "") in ["echanger", "rencontrer"]:
				continue                # on commerce, on accueille : leur fenêtre a son bouton « Parler »
			_garder(monture, 0, _boite(f.n, de, dir, Vector3(0.62, 1.8, 0.62)) - 0.05, "gens", f.n)
	_eau_et_champs(monture, de, dir, fond)
	if res["quoi"] != "" and res["m"] > mur + 0.3:
		res.merge({"quoi": "", "o": null}, true)      # derrière un mur
	if res["muet"] != null and res["quoi"] != "" and res["m"] < muet_m:
		res["muet"] = null
	match res["quoi"]:
		"objet":
			res["pres"] = a_portee(res["o"], dir, res["m"])
		"gens":
			res["pres"] = h.position.distance_to(res["o"].position) <= float(Donnees.ames["parler"]["portee_u"]) * (2.0 if res["o"] is Occupant else 1.0)
		"membre":
			res["pres"] = true
	return res


func _garder(m: Array, rang: int, t: float, quoi: String, o: Node) -> void:
	var r: Dictionary = m[0]
	if t == INF or rang > m[1] or rang == m[1] and t >= r["m"]:
		return
	m[1] = rang
	r.merge({"quoi": quoi, "o": o, "m": t}, true)


## Le long du regard, à portée de bras : la surface de l'eau, puis les cases d'un champ, épis compris.
func _eau_et_champs(m: Array, de: Vector3, dir: Vector3, fond: float) -> void:
	var carte: Node = vue.carte
	var r: Dictionary = m[0]
	var h: Node2D = vue.partie.humain
	var t := 0.2
	while t < minf(fond, float(conf()["bras_m"])):
		var q := de + dir * t
		var p := _plan(q)
		if carte.eau_a(p) != 0 and q.y <= vue.eau(p) and not carte.sur_pont(p):
			if t < r["m"] or m[1] > 0:
				var e: Node2D = carte._eau_salee if carte.eau_a(p) == 2 else carte._eau_douce
				# on boit au bord : l'eau la plus proche de lui dans cette direction
				var ici: Vector2 = h.position
				var s := 0.0
				while s < 1.0 and carte.eau_a(ici.lerp(p, s)) == 0:
					s += 0.05
				e.position = ici.lerp(p, minf(s, 1.0))
				m[1] = 0
				r.merge({"quoi": "objet", "o": e, "m": t, "sol": p}, true)
			return
		var c: Vector2i = carte.champs.case_de(p)
		if carte.champs.cases.has(c) and q.y <= vue.hauteur(p) + (0.06 if carte.champs.vide(c) else 0.75):
			if t < r["m"] or m[1] > 0:
				var o: Node = carte.champs.parcelle(c)
				r["sol"] = p
				if o != null:
					m[1] = 0
					r.merge({"quoi": "objet", "o": o, "m": t}, true)
			return
		t += 0.12


## Point de la 3D -> point du monde.
func _plan(q: Vector3) -> Vector2:
	return Vector2(q.x, q.z) * vue.U + vue.origine


## Où l'on voit une bête, en point du monde : là où est son corps en 3D, pas sa place dans les règles.
func place_vue(o: Node2D) -> Vector2:
	var vif: Node3D = vue._acteurs.get(o.get_instance_id()) if "def" in o and o.def.has("comportement") else null
	return _plan(vif.global_position) if vif != null and is_instance_valid(vif) and vif.visible and vif._ici != Vector2.INF else o.position


## Peut-on l'atteindre d'ici ? Une bête, selon l'arme qu'on tient ; un bâtiment, d'où qu'on soit contre son mur.
func a_portee(o: Node, dir: Vector3, m: float) -> bool:
	var h: Node2D = vue.partie.humain
	var d := h.position.distance_to(place_vue(o))
	if o.def.has("chasse") and "abattue" in o and not o.abattue:
		if Elevage.nourrissable(o):
			return d <= o.portee() + o.emprise()
		if Chasse.arme(o.def) != "":
			return d <= Chasse.portee_coup(o) + float(Chasse.reglages("coup").get("tolerance_px", 12)) * 0.5
		return d <= float(Chasse.reglages("predateur").get("defense_px", 95))      # on crie, ou l'on dit ce qui manque
	var r := maxf(float(conf()["portee_u"]), float(o.def.get("portee_action_px", 0)))
	if vue.carte.repond_a(o, Etat.geste_vise()):
		r = maxf(r, Etat.portee_visee(Etat.geste_vise()))      # un harpon va plus loin que le bras
	return d <= r + o.emprise() or m * Vector2(dir.x, dir.z).length() * vue.U <= r


# ------------------------------------------------------------------ le regard contre les formes
## À combien de mètres le regard le touche (INF : jamais), et comment : [mètres, 0 ou 2 (la ramure d'un arbre)].
func _touche(o: Node, de: Vector3, dir: Vector3) -> Array:
	if Defrichage.souche(o):
		return [_boite(o, de, dir, Vector3(0.9, 0.5, 0.9)), 0]
	if o._tablier != null:
		return [_boite(o, de, dir, Vector3(1.6, 1.4, 1.6)), 0]
	var nom: String = vue.modele_de(o.def, o.position)
	var fixe: bool = o.est_bati() or o.def.has("passage")
	if not o.chantier.is_empty():
		nom = vue.modele_de(Donnees.objets.get(str(vue.carte.camp.recette(str(o.chantier.get("recette", ""))).get("place_objet", "")), {}), o.position)
		fixe = true
	if nom == "" or not vue.existe(nom):
		var t: Vector2 = o.rect_clic().size / vue.U
		var l := maxf(t.x, 1.0 if fixe else 0.4)
		return [_boite(o, de, dir, Vector3(l, maxf(t.y, 1.9 if o.def.has("passage") else 0.3), l)), 0]
	var b: AABB = vue.maillage(nom).get_aabb()
	var vif: Node3D = vue._acteurs.get(o.get_instance_id()) if o.def.has("comportement") or o.def.has("aquatique") else null
	if vif != null and vif._corps != null:      # une bête, là où on la voit ; couchée, elle s'étale
		var t: Transform3D = vif._corps.global_transform
		if o.get("abattue"):
			b = AABB(Vector3(-b.size.y * 0.6, -0.1, b.position.z), Vector3(b.size.y * 1.2, maxf(b.size.x, 0.35), b.size.z))
		return [_dans(b.grow(float(conf()["aise_bete_m"])), t, de, dir), 0]
	var pose: Basis = Basis.IDENTITY if fixe and not o.chantier.is_empty() else vue.pose_de(o.def, nom, o.position, Vector3.ZERO).basis
	var t := Transform3D(Basis(Vector3.UP, -o.angle_3d()) * pose, vue.vers3(o.position))
	if fixe or o.def.has("minage"):
		return [_maille(nom, b, t, de, dir) if o.chantier.is_empty() else _dans(b, t, de, dir), 0]
	if b.size.y * pose.get_scale().y > 2.6:      # un arbre : son tronc d'abord
		var tronc := float(conf()["tronc_m"])
		var h: float = b.size.y * pose.get_scale().y
		var k := _boite(o, de, dir, Vector3(tronc, h, tronc))
		if k < INF:
			return [k, 0]
		if dir.y <= 0.0 or h < 3.0 and dir.y < 0.1:      # sous ses branches, regarder le sol n'est pas viser l'arbre
			return [INF, 2]
		return [_dans(AABB(b.position + Vector3(0, b.size.y * 0.3, 0), b.size * Vector3(1, 0.7, 1)), t, de, dir), 2]
	if str(o.def.get("categorie", "")) == "buisson":      # un buisson est rond : ses coins de boîte ne sont que de l'air
		return [_dans_l_oeuf(b, t, de, dir), 0]
	return [_dans(_au_moins(b, float(conf()["petit_m"])), t, de, dir), 0]


## L'œuf qui tient dans la boîte, un rien plus large qu'elle au milieu.
func _dans_l_oeuf(b: AABB, t: Transform3D, de: Vector3, dir: Vector3) -> float:
	var inv := Transform3D(t.basis * Basis.from_scale(b.size * 0.53), t * b.get_center()).affine_inverse()
	var o := inv * de
	if o.length() < 1.0:
		return 0.05
	var d := (inv.basis * dir).normalized()
	var k := -o.dot(d)
	var reste := 1.0 - (o + d * k).length_squared()
	return INF if k < 0.0 or reste < 0.0 else de.distance_to(inv.affine_inverse() * (o + d * (k - sqrt(reste))))


## Une petite chose posée au sol se vise sans peine : sa boîte a toujours au moins cette largeur.
func _au_moins(b: AABB, cote: float) -> AABB:
	var t := b.size.max(Vector3(cote, cote * 0.6, cote))
	return AABB(b.get_center() - t / 2.0, t)


func _boite(o: Node2D, de: Vector3, dir: Vector3, t: Vector3) -> float:
	var a: Node3D = vue._acteurs.get(o.get_instance_id())
	var pied: Vector3 = a.position if a != null and a._ici != Vector2.INF else vue.vers3(o.position)
	return _dans(AABB(Vector3(-t.x / 2.0, -0.1, -t.z / 2.0), t + Vector3(0, 0.1, 0)), Transform3D(Basis.IDENTITY, pied), de, dir)


func _dans(b: AABB, t: Transform3D, de: Vector3, dir: Vector3) -> float:
	var inv := t.affine_inverse()
	var o := inv * de
	if b.has_point(o):
		return 0.05
	var p = b.intersects_ray(o, (inv.basis * dir).normalized())
	return INF if p == null else de.distance_to(t * (p as Vector3))


## Au plus juste : les triangles mêmes du modèle.
func _maille(nom: String, b: AABB, t: Transform3D, de: Vector3, dir: Vector3) -> float:
	if _dans(b.grow(0.05), t, de, dir) == INF:
		return INF
	if not _formes.has(nom):
		_formes[nom] = _mouler(nom)
	var inv := t.affine_inverse()
	var o := inv * de
	var q := PhysicsRayQueryParameters3D.create(o, o + (inv.basis * dir).normalized() * 200.0)
	q.hit_from_inside = true
	var r: Dictionary = PhysicsServer3D.space_get_direct_state(_formes[nom][0]).intersect_ray(q)
	return INF if r.is_empty() else de.distance_to(t * (r["position"] as Vector3))


## Le moule d'un modèle : ses triangles, seuls dans un espace à eux où rien ne bouge. Le moteur y cherche bien plus vite
## que nous, et le monde des débris n'en sait rien.
func _mouler(nom: String) -> Array:
	var forme: ConcavePolygonShape3D = vue.maillage(nom).create_trimesh_shape()
	forme.backface_collision = true
	var espace := PhysicsServer3D.space_create()
	var corps := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(corps, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(corps, forme.get_rid())
	PhysicsServer3D.body_set_space(corps, espace)
	return [espace, corps, forme]


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE:
		for m in _formes.values():
			PhysicsServer3D.free_rid(m[1])
			PhysicsServer3D.free_rid(m[0])


# ------------------------------------------------------------------ bâtir, tracer, retirer
## Le point du sol que montre le milieu de l'écran, jamais trop près de lui ni à l'autre bout du pays.
func sol_vise(q: Vector2, pres := 0.0, loin := 0.0) -> Vector2:
	var h: Vector2 = vue.partie.humain.position
	var d: Vector2 = vue.vers_monde(q) - h
	var dir := d.normalized() if d.length() > 1.0 else Vector2(-sin(vue.lacet), -cos(vue.lacet))
	return h + dir * clampf(d.length(), pres, loin if loin > 0.0 else float(conf()["trace_u"]))


## Où tenir le plan d'un bâtiment : sous le point du milieu, à ses pas au moins, pour qu'on le voie en entier.
func place_du_plan(q: Vector2) -> Vector2:
	var p: Node = vue.partie
	if p.placement["fantome"] is Pont:
		return sol_vise(q, 20.0, float(conf()["pose_u"]))
	var r: Rect2 = Rect2(-8, -8, 16, 16) if p.placement.get("meuble", false) else p.camp.sol_de(p.placement["recette"]["place_objet"], Vector2.ZERO, p.placement["tour"])
	var demi := r.size.length() / 2.0
	return sol_vise(q, minf(demi + 12.0, 200.0) if demi > 16.0 else 14.0, float(conf()["pose_u"]) + demi)


## La façade tournée vers celui qui bâtit : on voit la porte, on y entrera par là.
func tour_de_face() -> float:
	var cran := deg_to_rad(float(Donnees.camp["placement"]["cran_degres"]))
	return wrapf(roundf(vue.lacet * -1.0 / cran) * cran, -PI, PI)


## Le bâtiment visé (gomme : toute chose), d'aussi loin qu'on le voit bien.
func a_retirer(tout: bool) -> Node:
	var de: Vector3 = vue.camera.project_ray_origin(milieu())
	var dir: Vector3 = vue.camera.project_ray_normal(milieu())
	var res: Node = null
	var pres: float = de.distance_to(vue.vers3(vue.vers_monde(milieu()))) + 0.5
	var camp: Node = vue.partie.camp
	for o in (vue.carte.autour(vue.partie.humain.position, float(conf()["retire_u"])) if tout else vue.carte.places):
		if not is_instance_valid(o) or o.is_queued_for_deletion() or not o.visible or not "def" in o:
			continue
		if not tout and (o.def.has("meuble") or o.chantier.is_empty() and o != camp.feu() and camp.recette_du_bati(o).is_empty()):
			continue
		if o.position.distance_to(vue.partie.humain.position) > float(conf()["retire_u"]) + o.emprise():
			continue
		var t: Array = _touche(o, de, dir)
		if t[0] < pres:
			pres = t[0]
			res = o
	return res


# ------------------------------------------------------------------ la touche et le clic
## Un appui neuf : « main » (la touche d'action) ou « outil » (le clic gauche).
func appuyer(quoi: String, q := Vector2.INF) -> void:
	_tenu_s = 0.0
	_plein_dit = false
	_tient = quoi if q == Vector2.INF else ""
	_agir(quoi, false, milieu() if q == Vector2.INF else q)


func relacher(quoi := "") -> void:
	if quoi == "" or _tient == quoi:
		_tient = ""


func tient() -> String:
	return _tient


## À chaque image : ce qu'on garde enfoncé recommence, sur ce qu'on vise à cet instant et sur rien d'autre.
func suivre(delta: float) -> void:
	var h: Node2D = vue.partie.humain
	if Defrichage.a_la_main and _tient == "" and not h.occupe():
		Defrichage.a_la_main = false
	if _tient == "":
		return
	_tenu_s += delta
	if _tenu_s >= float(conf()["repete_s"]) and not h.occupe():
		_agir(_tient, true, milieu())


func _agir(quoi: String, encore: bool, q: Vector2) -> void:
	var h: Node2D = vue.partie.humain
	if h == null or not Etat.vivant or h.occupe() or not vue.partie.placement.is_empty():
		return
	if quoi == "outil" and _outil(encore, q):
		return
	Defrichage.a_la_main = true        # le bâton à fouir n'arrache que d'un clic : la touche cueille
	_faire(viser(q), encore)


## Se sert de ce qu'on vise. encore : la touche est tenue, on ne recommence que ce qui se recommence.
func _faire(v: Dictionary, encore: bool) -> void:
	var p: Node = vue.partie
	var hud: Node = p.hud
	var o: Node = v["o"]
	if encore and (v["quoi"] != "objet" or not v["pres"] or not _se_repete(o)):
		return
	match v["quoi"]:
		"membre":
			hud.ouvrir_taches(o)
		"gens":
			if v["pres"]:
				hud.ouvrir_causerie(o)
			else:
				Etat.refuser(str(Donnees.toucher["texte_trop_loin"]))
		"objet":
			if v["pres"]:
				_servir(o, encore)
			else:
				Etat.refuser(str(Donnees.toucher["texte_trop_loin"]))
		_:
			var raison := ""
			if v["muet"] != null:
				raison = v["muet"].pourquoi_rien()
			elif p.humain.position.distance_to(v["sol"]) < float(conf()["sol_u"]) + 10.0:
				raison = p.monde.champs.pourquoi_rien(v["sol"])
			if raison != "":
				Etat.refuser(raison)
			elif p.monde.cite != null and p.monde.cite.existe() and p.monde.cite.perils.toucher(vue.point_vise(milieu())):
				pass                         # une maison de la cité en feu
			else:
				Etat.refuser_pour("rien_vise")


func _servir(o: Node, encore: bool) -> void:
	var p: Node = vue.partie
	var v: Dictionary = o.verifier()
	if encore and not v["ok"]:
		if v.get("trop_lourd", false) and not _plein_dit:
			_plein_dit = true
			Etat.sac_plein.emit()
		return
	if not encore:
		p._touche = o                    # un bâtiment ouvre sa fenêtre, comme d'un toucher
	p.agir_sur(o)
	if not v["ok"]:
		p.hud._montrer_outil(v)


## Ce qui recommence tant qu'on tient : jamais une fenêtre ni une porte.
func _se_repete(o: Node) -> bool:
	if "case" in o:
		return true
	return str(o.def.get("action", "")) in conf()["repete"] and not o.est_entree() and not vue.partie.ouvre_un_poste(o, true)


## Le clic gauche, un outil en main : il travaille ce qu'on vise, la terre comprise. Faux : rien en main qui serve, ou rien
## que l'outil change : c'est la main qui s'en occupe.
func _outil(encore: bool, q: Vector2) -> bool:
	var id := Etat.en_main()
	var gestes: Array = Etat._gestes(id)
	if gestes.is_empty():
		return false
	var p: Node = vue.partie
	var carte: Node = p.monde
	Defrichage.a_la_main = false
	var v := viser(q)
	var o: Node = v["o"]
	var au_sol: bool = p.humain.position.distance_to(v["sol"]) <= float(conf()["sol_u"])
	if v["quoi"] in ["membre", "gens"]:
		return false
	if "becher" in gestes and au_sol and (o == null or not v["pres"] or "case" in o or o.def.get("a_defaut", false)) and v["muet"] == null:
		_becher(carte.champs.case_de(v["sol"]), encore)
		return true
	if "degager" in gestes and o == null and au_sol:
		var d: Vector2 = carte.detail_au_sol(v["sol"], 14.0, v["sol"])
		if d != Vector2.INF:
			carte.sol_a_nu.position = d
			p.agir_sur(carte.sol_a_nu)
			return true
	if o != null and v["pres"]:
		return false                     # sa hache sur l'arbre, sa lance sur la bête ; sinon la main s'en sert comme elle peut
	if o != null and not (o.def.has("chasse") or "chasser" in gestes):
		return false                     # trop loin : on le dit
	if not encore:
		_coup(id, gestes, v)
	return true


## Le milieu de la case que l'outil va travailler, ou INF : houe en main, terre à portée, et quelque chose à y faire.
func case_visee() -> Vector2:
	if not "becher" in Etat._gestes(Etat.en_main()) or not vue.partie.placement.is_empty() or vue.partie.hud.trace.actif or vue.partie.hud.outils.actif:
		return Vector2.INF
	var v := vu()
	var o: Node = v["o"]
	if v["muet"] != null or vue.partie.humain.position.distance_to(v["sol"]) > float(conf()["sol_u"]) or o != null and v["pres"] and not ("case" in o or o.def.get("a_defaut", false)):
		return Vector2.INF
	var champs: Champs = vue.carte.champs
	var c := champs.case_de(v["sol"])
	var a := champs.action_de(c)
	return Vector2.INF if a == "" or a == "becher" and not champs.bechable(c)["ok"] else champs.centre(c)


func _becher(c: Vector2i, encore: bool) -> void:
	var champs: Champs = vue.carte.champs
	var action := champs.action_de(c)
	var raison := ""
	if action == "":
		raison = champs.pourquoi_rien(champs.centre(c))
	elif action == "becher":
		raison = champs.bechable(c)["raison"]
	elif action == "semer":
		raison = champs.peut_semer(true, str(champs.cases[c]["av"]), c)["raison"]
	if raison != "":
		if not encore:
			Etat.refuser(raison)
		return
	if action != "":
		_servir(champs.parcelle(c), encore)


## Un coup dans le vide, avec le mouvement de l'outil ; une arme de jet tire là où l'on vise.
func _coup(id: String, gestes: Array, v: Dictionary) -> void:
	var h: Node2D = vue.partie.humain
	if not h.peut_travailler():
		return
	var vers: Vector2 = v["sol"] - h.position
	var dir := vers.normalized() if vers.length() > 1.0 else Vector2(-sin(vue.lacet), -cos(vue.lacet))
	if "chasser" in gestes and Chasse.arme_de_jet(id):
		if not Chasse.approvisionnee(id):
			Etat.refuser(str(Chasse._sans_munition(id)["raison"]))
			return
		var c := Chasse.coup(id)
		var ou: Vector2 = h.position + dir * clampf(vers.length(), 24.0, float(conf()["tir_u"]))
		h.geste(c["duree"], Callable(), ou, Chasse.geste_d_arme())
		var vol := clampf(h.position.distance_to(ou) / maxf(1.0, float(c["vol"])), 0.12, 0.7)
		h.au_moment(float(c["depart"]) / maxf(0.1, h.sprite.speed_scale), vol, func(): _trait_perdu(id, ou))
		return
	var anims: Dictionary = Donnees.outils_en_main["animations"]
	for a in anims:
		if anims[a] is Dictionary and str(anims[a].get("geste", "")) in gestes and Outillage.mouvement(a, id) != "":
			h.geste(float(Outillage.reglages(Outillage.mouvement(a, id)).get("duree", 0.8)), Callable(), h.position + dir * 20.0, a)
			return


## La flèche tirée dans le vide se plante où elle tombe, à reprendre si elle n'est ni cassée ni à l'eau.
func _trait_perdu(id: String, ou: Vector2) -> void:
	var m := Chasse.munition(id)
	if m.is_empty() or Etat.creatif or Etat.invite or not Etat.retirer({str(m["ressource"]): 1}):
		return
	var alea := RandomNumberGenerator.new()
	alea.seed = hash([Etat.graine, "trait", Etat.temps_jeu])
	if alea.randf() < float(m.get("au_sol", 0.0)) and vue.carte.eau_a(ou) == 0:
		vue.carte.placer_objet(str(m["trace"]), ou.round())
