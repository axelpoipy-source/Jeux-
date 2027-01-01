extends Node
## Entrer dans les habitations et s'y installer (demande d'Axel du 23/12 : « rentrer à l'intérieur et
## construire comme si c'était ma maison »). Chaque habitation s'ouvre la première fois sur sa propre
## pièce (GenerateurCarte.interieurs) ; ce qu'on y pose est un objet de la carte comme un autre
## (carte.places), donc gardé à sa place par la sauvegarde et montré aux invités. Tout le contenu vient
## de data/carte/interieurs.json, data/recettes/interieur.json et du bloc « meuble » des objets.

var partie: Node = null
var etages: Node = preload("res://scripts/etages.gd").new()      # les grands bâtiments, étage par étage
var portes: Node = preload("res://scripts/portes_cite.gd").new()  # celles des bâtiments que la cité a bâtis


func _ready() -> void:
	etages.it = self
	add_child(etages)
	portes.it = self
	add_child(portes)


func conf() -> Dictionary:
	return Donnees.interieurs


func _mot(cle: String) -> String:
	return str(conf()["messages"][cle])


func carte() -> Node:
	return partie.monde


## Rang de la pièce où est le personnage dirigé, -1 s'il est ailleurs.
func rang_ici() -> int:
	if partie.humain == null or carte() == null:
		return -1
	return carte().gen.rang_interieur(partie.humain.position)


## Où reprendre la partie pour qui l'a quittée en p : un étage ou un grand bâtiment n'existe qu'en relief ; rouverte
## à plat, la partie reprend devant sa porte.
func au_sol_connu(p: Vector2) -> Vector2:
	var rang: int = carte().gen.rang_interieur(p)
	if rang < 0 or carte().gen.en_relief:
		return p
	var e: Dictionary = carte().gen.interieurs[rang]
	if int(e.get("etage", 0)) == 0 and Donnees.interieurs["batiments"].has(str(e["id"])):
		return p
	return carte().position_dehors(p)


# ------------------------------------------------------------------ entrer, sortir
## Rang de la pièce de cette habitation ; la première fois, elle s'ouvre avec ce qu'on y trouve déjà.
func ouvrir(o: Node) -> int:
	var liste: Array = carte().gen.interieurs
	if o.piece >= 0 and o.piece < liste.size():
		if not Etat.invite:
			etages.batir(o.piece)
		return o.piece
	if Etat.invite:
		return -1
	liste.append({"id": o.def["id"], "x": o.position.x, "y": o.position.y, "biome": carte().biome_climat_a(o.position)})
	if o.tour != 0.0:
		liste[-1]["tour"] = o.tour
	o.piece = liste.size() - 1
	etages.batir(o.piece)
	var chez: int = etages.logement(o.piece)
	for m in conf()["batiments"].get(str(o.def["id"]), {}).get("meubles", []):
		var r: Dictionary = partie.camp.recette(str(m[0]))
		if r.is_empty():
			continue
		var p: Vector2 = carte().gen.porte(o.piece) + Vector2(float(m[1]), float(m[2]))
		if chez != o.piece:                # dans une tour : chez lui, pas dans le hall
			p = proposer(r, etages.zone(chez).position + Vector2(20, 90))
		if p != Vector2.INF:
			carte().placer_objet(str(r["place_objet"]), p)
	return o.piece


func entrer(o: Node) -> void:
	if partie._passe or partie.humain == null or partie.vue_haute or o.en_feu():
		return
	var rang := ouvrir(o)
	if rang < 0:
		return
	partie.annuler_placement()
	Sons.moment("entrer", o.position, str(o.def["id"]))
	await _dedans(rang, str(o.def["id"]))


## Même chose pour un bâtiment de la cité, qui n'est pas un objet de la carte (scripts/portes_cite.gd).
func aller_dedans(rang: int, id: String, d_ou: Vector2) -> void:
	partie.annuler_placement()
	Sons.moment("entrer", d_ou, id)
	await _dedans(rang, id)


func _dedans(rang: int, id: String) -> void:
	var f: Array = conf()["fondu_s"]
	var but: Vector2 = carte().gen.porte(rang) - Vector2(0, float(conf()["porte"]["arrivee_px"]))
	var places := int(Donnees.objets.get(id, {}).get("camp", {}).get("places", 6 if etages.vaut(id) else 1))
	await partie._traverser(but, "batiment_entre", "", float(f[0]), float(f[1]), places)


func sortir() -> void:
	if partie._passe or rang_ici() < 0:
		return
	partie.annuler_placement()
	var f: Array = conf()["fondu_s"]
	await partie._traverser(carte().position_dehors(partie.humain.position), "batiment_quitte", "", float(f[0]), float(f[1]))


## Chaque image : en marchant droit dans la porte d'une habitation, on entre ; de même pour en sortir.
func suivre() -> void:
	_suivre_feux()
	if not partie._passe and carte() != null:
		etages.suivre()
	var h: Node2D = partie.humain
	if partie._passe or h == null or carte() == null or h.occupe():
		return
	var rang := rang_ici()
	if rang < 0:
		return
	if etages.etage(rang) > 0:
		return
	carte().bientot = carte().position_dehors(h.position)      # le dehors reste prêt derrière la porte
	var d: Vector2 = h.position - carte().gen.porte(rang)
	if h.pousse.y > 0.5 and d.y >= -float(conf()["marche"]["profondeur_px"]) - float(conf()["porte"]["seuil_px"]) \
			and absf(d.x) <= float(conf()["porte"]["demi_largeur"]):
		sortir()


## Le personnage dirigé marche-t-il droit dans la porte de cette habitation ?
func devant_la_porte(o: Node, h: Node2D) -> bool:
	var m: Dictionary = conf()["marche"]
	var d: Vector2 = o.vu_de_face(h.position) - Vector2(porte_x(o), 0)
	return h.pousse.rotated(-o.angle_3d()).y < -0.7 and absf(d.x) <= float(m["demi_largeur_px"]) and d.y >= 0.0 \
		and d.y <= o.devant() + float(m["profondeur_px"])


func porte_x(o: Node) -> float:
	var x := float(conf()["batiments"].get(str(o.def["id"]), {}).get("porte_x", 0))
	return -x if o.sprite != null and o.sprite.flip_h else x


## Tous ceux qui sont dans cette pièce se retrouvent devant sa porte.
func faire_sortir(rang: int) -> void:
	var k := 0
	for h in partie.humains.values():
		if is_instance_valid(h) and etages.bas(carte().gen.rang_interieur(h.position)) == etages.bas(rang):
			var dehors: Vector2 = carte().position_dehors(h.position)
			h.annuler()
			h.position = partie._place_libre_pres_de(dehors, k)
			k += 1
			if h == partie.humain:
				partie.annuler_placement()
				partie._recadrer()


# ------------------------------------------------------------------ meubles
static func est_meuble(o: Node) -> bool:
	return is_instance_valid(o) and not o.is_queued_for_deletion() and o.def.has("meuble")


func dans(rang: int) -> Array:
	if rang < 0:
		return []
	return carte().places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() \
		and carte().gen.rang_interieur(o.position) == rang)


func meubles(rang: int) -> Array:
	return dans(rang).filter(func(o): return est_meuble(o))


## Ce qu'une maison bien meublée apporte chaque jour à la tribu (Axel, 24/12) : le « confort » de chaque
## sorte de meuble posé chez soi, compté une fois, jusqu'à un plafond.
func confort() -> float:
	var sortes := {}
	for o in carte().places:
		if est_meuble(o) and o.def.has("confort") and carte().gen.rang_interieur(o.position) >= 0 and not chez_d_autres(o.position):
			sortes[o.def["id"]] = float(o.def["confort"])
	return minf(float(conf()["confort_max"]), sortes.values().reduce(func(a, b): return a + b, 0.0))


## Ce que la tribu sait poser chez elle, dans l'ordre de la fenêtre.
func recettes() -> Array:
	var res := []
	for id in conf()["fenetre"]["recettes"]:
		var r: Dictionary = partie.camp.recette(str(id))
		if not r.is_empty() and Etat.savoir_atteint(r):
			res.append(r)
	return res


## Pourquoi cette recette ne se pose pas dans cette pièce (« » si elle s'y pose).
func refus(r: Dictionary, rang: int) -> String:
	if rang < 0:
		return _mot("dehors")
	if etages.refus(rang) != "":
		return etages.refus(rang)
	return "" if Donnees.objets.get(str(r.get("place_objet", "")), {}).has("meuble") else _mot("pas_ici")


## Place au sol d'un meuble posé en p : étalé, presque tout son dessin (les coins sont ronds) ; debout, son pied.
func emprise(id: String, p: Vector2) -> Rect2:
	var d: Dictionary = Donnees.objets[id]
	var c: Array = d["sprite"]["cadre"]
	var e: Array = Donnees.emprises.get(id, [-float(c[0]) / 2.0, -float(c[1]), float(c[0]) / 2.0, 0.0])
	var m: Dictionary = d.get("meuble", {})
	var haut := float(e[1]) if m.get("plat", false) else float(e[3]) - float(m.get("profondeur", 8))
	var r := Rect2(p + Vector2(float(e[0]), haut), Vector2(float(e[2]) - float(e[0]), float(e[3]) - haut))
	return r.grow_individual(-r.size.x * ROND, -r.size.y * ROND, -r.size.x * ROND, -r.size.y * ROND) if m.get("plat", false) else r


const ROND := 0.06          # part d'un lit ou d'une peau que ses coins arrondis laissent libre
const MASQUE := 0.7         # part de la hauteur d'un meuble debout qui ne doit rien cacher derrière lui

## Deux meubles se gênent-ils ? L'un est posé sur l'autre, ou le cacherait.
func _se_genent(a: String, pa: Vector2, b: String, pb: Vector2) -> bool:
	return _avec_masque(a, emprise(a, pa)).intersects(_avec_masque(b, emprise(b, pb)))


func _avec_masque(id: String, z: Rect2) -> Rect2:
	if Donnees.objets[id].get("meuble", {}).get("plat", false):
		return z
	var e: Array = Donnees.emprises.get(id, [0.0, 0.0, 0.0, 0.0])
	return z.expand(Vector2(z.position.x, minf(z.position.y, z.end.y - (float(e[3]) - float(e[1])) * MASQUE)))


## Ce meuble tient-il en p ? sur le sol, sans rien chevaucher, la porte libre, et l'on peut encore aller
## partout. sauf : le meuble qu'on déplace. Renvoie {ok, raison, gene}.
func place_valide(r: Dictionary, p: Vector2, sauf: Node = null) -> Dictionary:
	var rang: int = carte().gen.rang_interieur(p)
	var non := refus(r, rang)
	if non != "":
		return {"ok": false, "raison": non}
	var id := str(r["place_objet"])
	var z := emprise(id, p)
	var chez: Rect2 = etages.zone(rang).grow(0.5)
	var c: Dictionary = carte().gen.piece(rang)
	for q in [z.position, Vector2(z.end.x, z.position.y), Vector2(z.position.x, z.end.y), z.end, z.get_center()]:
		if not carte().gen.sol_piece(q, 1.0) or not chez.has_point(q):
			return {"ok": false, "raison": _mot("hors")}
	if c.has("murs") and carte().gen.solides(str(carte().gen.interieurs[rang]["plan"]))["rects"].any(func(m): return m.intersects(Rect2(z.position - carte().gen.porte(rang), z.size))):
		return {"ok": false, "raison": _mot("hors")}
	var m: Dictionary = Donnees.objets[id]["meuble"]
	var porte: Vector2 = carte().gen.porte(rang)
	var dg: Array = conf()["porte"]["degagement"]
	if not m.get("dessous", false) and z.intersects(Rect2(porte - Vector2(float(dg[0]) / 2.0, float(dg[1])), Vector2(float(dg[0]), float(dg[1]) + 8.0))):
		return {"ok": false, "raison": _mot("porte")}
	var la := dans(rang).filter(func(o): return o != sauf)
	for o in la:
		if bool(o.def.get("meuble", {}).get("dessous", false)) != bool(m.get("dessous", false)):
			continue          # une natte passe sous le reste, mais pas sous une autre natte
		if _se_genent(id, p, str(o.def["id"]), o.position):
			return {"ok": false, "raison": _mot("place_prise"), "gene": o}
	var rayon := rayon_de(id)
	if rayon > 0.0:
		for h in partie.humains.values():
			if is_instance_valid(h) and h != partie.humain and _dans_l_ellipse(h.position, p, rayon + 4.0):
				return {"ok": false, "raison": _mot("quelqu_un"), "gene": h}
		if not _on_passe(rang, la, id, p, rayon):
			return {"ok": false, "raison": _mot("enferme")}
	return {"ok": true, "raison": ""}


## Rayon qui bloque le passage autour d'un objet, comme objet_carte.configurer.
func rayon_de(id: String) -> float:
	var d: Dictionary = Donnees.objets[id]
	var s: Dictionary = Donnees.carte["peuplement"]["solides"]
	return float(d["sprite"]["cadre"][0]) * float(s.get(id, s.get(str(d.get("categorie", "")), 0.0)))


static func _dans_l_ellipse(q: Vector2, centre: Vector2, r: float) -> bool:
	return ((q - centre) * Vector2(1, 2)).length() < r


const PAS := 4.0

## Avec ce meuble de plus, peut-on encore aller de la porte à chaque meuble, et dans la moitié de la pièce ?
func _on_passe(rang: int, la: Array, id: String, p: Vector2, rayon: float) -> bool:
	var gen: GenerateurCarte = carte().gen
	var porte := gen.porte(rang)
	var solides := [[p, rayon + 4.0]]
	var buts := [p]
	for o in la:
		buts.append(o.position)
		if o.rayon_solide > 0.0:
			solides.append([o.position, o.rayon_solide + 4.0])
	var marge := float(conf()["marge_corps_px"])
	var libres := {}
	var chez: Rect2 = etages.zone(rang)
	var grand := gen.piece(rang).has("murs")
	for j in range(int((porte.y - chez.end.y) / PAS), int((porte.y - chez.position.y) / PAS) + 1):
		for i in range(ceili((chez.position.x - porte.x) / PAS), floori((chez.end.x - porte.x) / PAS) + 1):
			var q := porte + Vector2(i, -j) * PAS
			if gen.sol_piece(q, marge) and not solides.any(func(s): return _dans_l_ellipse(q, s[0], s[1])):
				libres[Vector2i(i, j)] = true
	var vus := {}
	var file: Array = []
	for j in [0, 1, 2]:
		if libres.has(Vector2i(0, j)):
			file = [Vector2i(0, j)]
			vus[file[0]] = true
			break
	if grand:                              # d'un appartement, on part du palier : sa porte est au fond
		for j in range(int((porte.y - chez.position.y) / PAS) - 3, 0, -1):
			for i in range(floori((chez.end.x - porte.x) / PAS), ceili((chez.position.x - porte.x) / PAS), -1):
				if file.is_empty() and libres.has(Vector2i(i, j)) and porte.x + i * PAS > chez.get_center().x:
					file = [Vector2i(i, j)]
					vus[file[0]] = true
	while not file.is_empty():
		var a: Vector2i = file.pop_back()
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if libres.has(a + v) and not vus.has(a + v):
				vus[a + v] = true
				file.append(a + v)
	if vus.size() * 2 < libres.size():
		return false
	return buts.all(func(b): return vus.keys().any(func(k): return (porte + Vector2(k.x, -k.y) * PAS).distance_to(b) <= 24.0))


## La place libre la plus proche de p pour cette recette, ou INF.
func proposer(r: Dictionary, p: Vector2, sauf: Node = null) -> Vector2:
	var rang: int = carte().gen.rang_interieur(p)
	if refus(r, rang) != "":
		return Vector2.INF
	var z: Rect2 = etages.zone(rang)
	var points := []
	for j in range(0, int(z.size.y) + 1, 5):
		for i in range(0, int(z.size.x) + 1, 6):
			points.append(Vector2(z.position.x + i, z.end.y - j))
	points.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p))
	for q in points:
		if place_valide(r, q, sauf)["ok"]:
			return q
	return Vector2.INF


## La recette qui pose cet objet : elle dit ce qu'il a coûté.
func recette_de(o: Node) -> Dictionary:
	return Repertoire.recette_de(str(o.def["id"]))


## Paye et pose. Chez un invité, c'est l'hôte qui le fait.
func poser(r: Dictionary, p: Vector2) -> Node:
	if Etat.invite:
		Etat.pour_hote.emit("meubler", [str(r["id"]), p], false)
		return null
	if not place_valide(r, p)["ok"] or not Etat.savoir_atteint(r):
		return null
	if not Etat.possede(r.get("cout", {})):
		Etat.refuser(Langue.t("Il manque : ") + Etat.manquants(r["cout"]))
		return null
	Etat.retirer(r["cout"])
	var o: Node = carte().placer_objet(str(r["place_objet"]), p.round())
	_degager()
	Etat.signaler(str(r.get("evenement", "meuble_pose")))
	return o


func deplacer(o: Node, p: Vector2) -> bool:
	if chez_d_autres(o.position):
		Etat.refuser(_mot("cite"))
		return false
	if Etat.invite:
		Etat.pour_hote.emit("deplacer_meuble", [carte().reference(o), p], false)
		return true
	if not est_meuble(o) or carte().gen.rang_interieur(o.position) != carte().gen.rang_interieur(p) \
			or not place_valide(recette_de(o), p, o)["ok"]:
		return false
	o.position = p.round()
	_degager()
	return true


## Le meuble disparaît et rend ce qu'il a coûté.
func reprendre(o: Node) -> void:
	if chez_d_autres(o.position):
		Etat.refuser(_mot("cite"))
		return
	if Etat.invite:
		Etat.pour_hote.emit("reprendre_meuble", [carte().reference(o)], false)
		return
	if not est_meuble(o) or carte().gen.rang_interieur(o.position) < 0:
		return
	var rendu: Dictionary = recette_de(o).get("cout", {}).duplicate()
	_plus(rendu, o.contenu)
	var la: Vector2 = o.position
	carte().retirer_objet(o)
	if not Etat.peut_porter(rendu):
		partie.camp.emporter_ou_laisser(rendu, _au_sol(la))
	else:
		Etat.ajouter(rendu)


func _au_sol(p: Vector2) -> Vector2:
	return partie._place_libre_pres_de(p, 1)


## Celui qui vient de poser un meuble sous ses pieds fait un pas de côté.
func _degager() -> void:
	var h: Node2D = partie.humain
	if h != null and not carte().libre(h.position, 4.0, h):
		h.position = partie._place_libre_pres_de(h.position)


# ------------------------------------------------------------------ le râtelier
## Pend un outil du sac au râtelier o (demande d'Axel du 24/12). Chez un invité, c'est l'hôte qui le fait.
func pendre(o: Node, id: String) -> bool:
	if not Etat.est_outil(id) or Etat.quantite_libre(id) <= 0:
		Etat.refuser(_mot("pas_outil"))
		return false
	if o.outils_pendus() >= o.crochets():
		Etat.refuser(_mot("crochets_pris"))
		return false
	if Etat.invite:
		Etat.pour_hote.emit("pendre", [carte().reference(o), id], false)
		return true
	Etat.lacher(id, 1)
	_plus(o.contenu, {id: 1})
	o.maj_ratelier()
	return true


## Reprend au sac un outil du râtelier.
func decrocher(o: Node, id: String) -> bool:
	if int(o.contenu.get(id, 0)) <= 0:
		return false
	if Etat.place_au_sac(id) <= 0:
		Etat.refuser_pour("sac_plein")
		return false
	if Etat.invite:
		Etat.pour_hote.emit("decrocher", [carte().reference(o), id], false)
		return true
	o.contenu[id] -= 1
	if o.contenu[id] <= 0:
		o.contenu.erase(id)
	o.maj_ratelier()
	Etat.ajouter({id: 1})
	return true


# ------------------------------------------------------------------ le feu chez soi
var _averti := false              # chez un invité, dont les évènements vus sont ceux de l'hôte
var _feu_vu := 0.0                 # heure de jeu du dernier regard
var _prend: Dictionary = {}        # habitation -> depuis combien de temps une flamme y couve
var _dit: Dictionary = {}          # habitation en feu -> phrases déjà dites

const REGARD_S := 0.25


## Ce meuble mettrait-il le feu à cette pièce ? (demande d'Axel du 24/12 : prévenir, sans interdire)
func risque(r: Dictionary, rang: int) -> bool:
	return not Etat.creatif and _brulerait(rang) and Donnees.objets.get(str(r.get("place_objet", "")), {}).has("flammes")


func _brulerait(rang: int) -> bool:
	return bool(carte().gen.piece(rang).get("brule", false))


## L'avertissement, la première fois de la partie ; ensuite « ».
func avertir() -> String:
	if Etat.evenements_vus.has("averti_feu") or Etat.invite and _averti:
		return ""
	_averti = true
	Etat.evenements_vus["averti_feu"] = true
	return str(conf()["feu"]["avertir"])


## L'habitation dont voici la pièce, ou null.
func maison(rang: int) -> Node:
	for o in carte().places:
		if is_instance_valid(o) and rang >= 0 and o.piece == etages.bas(rang) and not o.is_queued_for_deletion():
			return o
	return null


## Une flamme posée où tout est sec finit par prendre aux murs ; puis l'habitation brûle, et ceux qui
## s'attardent dedans en sortent brûlés.
func _suivre_feux() -> void:
	if carte() == null or absf(Etat.temps_jeu - _feu_vu) < REGARD_S:
		return
	var pas := clampf(Etat.temps_jeu - _feu_vu, 0.0, 1.0)
	_feu_vu = Etat.temps_jeu
	for o in carte().places.duplicate():
		if not is_instance_valid(o) or o.piece < 0 or o.is_queued_for_deletion():
			continue
		if o.en_feu():
			_suivre_incendie(o)
		elif not Etat.invite and not Etat.creatif and _brulerait(o.piece) \
				and meubles(o.piece).any(func(m): return m.def.has("flammes")):
			_prend[o] = float(_prend.get(o, 0.0)) + pas
			if _prend[o] >= float(conf()["feu"]["prend_s"]):
				_prend.erase(o)
				o.embraser(Donnees.flammes[str(conf()["feu"]["incendie"])])
				_suivre_incendie(o)
		else:
			_prend.erase(o)


func _suivre_incendie(o: Node) -> void:
	var f: Dictionary = o._incendie
	if not f.has("dedans_s"):
		return
	var s: float = o.part_brulee() * float(f["duree_s"])
	var deja: Dictionary = _dit.get_or_add(o, {})
	var mot := "message_debut"
	if s >= float(f["dedans_s"]):
		if not deja.has("sortis"):
			deja["sortis"] = true
			if not Etat.invite:
				for h in partie.humains.values():
					if is_instance_valid(h) and etages.bas(carte().gen.rang_interieur(h.position)) == o.piece:
						Etat.blesser(h.membre_id, float(f["degats"]), str(f["cause"]))
			faire_sortir(o.piece)
		return
	if s >= float(f["alerte_s"]):
		mot = "message_alerte"
	if etages.bas(rang_ici()) != o.piece:
		mot = "message_dehors"
		if not deja.is_empty() or partie.humain == null or partie.humain.position.distance_to(o.position) > 400.0:
			return
	if not deja.has(mot) and partie.hud:
		deja[mot] = true
		partie.hud.phrase_au_dessus(str(f[mot]), partie.humain)


# ------------------------------------------------------------------ le bâtiment change ou disparaît
## Le bâtiment o prend la pièce de celui qu'il remplace. Ce qui ne tiendrait plus à sa place est rangé
## juste à côté.
func rendre_piece(o: Node, rang: int) -> void:
	if o == null or rang < 0 or rang >= carte().gen.interieurs.size():
		return
	o.piece = rang
	carte().gen.interieurs[rang]["id"] = o.def["id"]
	etages.rebatir(rang)
	for m in meubles(etages.logement(rang)):
		var r := recette_de(m)
		if not r.is_empty() and not place_valide(r, m.position, m)["ok"]:
			var q := proposer(r, m.position, m)
			if q != Vector2.INF:
				m.position = q.round()


## L'habitation o va disparaître : on ressort, et tout ce qu'elle contenait attend devant, en ballot.
func vider(o: Node) -> void:
	var rang: int = o.piece
	faire_sortir(rang)
	o.piece = -1
	var rendu := {}
	var feu: Dictionary = o.calcine()
	for m in etages.niveaux(rang).reduce(func(l, r): return l + dans(r), []):
		var a: Dictionary = recette_de(m).get("cout", {}).duplicate() if est_meuble(m) else {}
		if not feu.is_empty():
			for id in a.keys():
				if not id in feu["resiste"]:
					a.erase(id)
		_plus(rendu, a)
		_plus(rendu, m.contenu)      # les outils du râtelier se retrouvent toujours
		if est_meuble(m) or not m.contenu.is_empty():
			carte().retirer_objet(m)
	if not rendu.is_empty() and not Etat.creatif:      # en créatif, rien ne coûte : rien à rendre
		var id := str(Donnees.camp.get("reserve", {}).get("ballot", "ballot"))
		carte().placer_objet(id, o.position + Vector2(0, 4)).contenu = rendu
	if not feu.is_empty() and partie.hud:
		partie.hud.phrase_au_dessus(str(feu["message_fin"]), partie.humain)


## Chez quelqu'un d'autre : on regarde, on ne déplace ni n'emporte rien.
func chez_d_autres(p: Vector2) -> bool:
	return etages.entree(etages.bas(carte().gen.rang_interieur(p))).has("lot")


static func _plus(total: Dictionary, a: Dictionary) -> void:
	for id in a:
		total[id] = int(total.get(id, 0)) + int(a[id])
