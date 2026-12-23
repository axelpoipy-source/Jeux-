extends Node
## Entrer dans les habitations et s'y installer (demande d'Axel du 23/12 : « rentrer à l'intérieur et
## construire comme si c'était ma maison »). Chaque habitation s'ouvre la première fois sur sa propre
## pièce (GenerateurCarte.interieurs) ; ce qu'on y pose est un objet de la carte comme un autre
## (carte.places), donc gardé à sa place par la sauvegarde et montré aux invités. Tout le contenu vient
## de data/carte/interieurs.json, data/recettes/interieur.json et du bloc « meuble » des objets.

var partie: Node = null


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


# ------------------------------------------------------------------ entrer, sortir
## Rang de la pièce de cette habitation ; la première fois, elle s'ouvre avec ce qu'on y trouve déjà.
func ouvrir(o: Node) -> int:
	var liste: Array = carte().gen.interieurs
	if o.piece >= 0 and o.piece < liste.size():
		return o.piece
	if Etat.invite:
		return -1
	liste.append({"id": o.def["id"], "x": o.position.x, "y": o.position.y, "biome": carte().biome_climat_a(o.position)})
	o.piece = liste.size() - 1
	for m in carte().gen.piece(o.piece).get("meubles", []):
		var r: Dictionary = partie.camp.recette(str(m[0]))
		if not r.is_empty():
			carte().placer_objet(str(r["place_objet"]), carte().gen.porte(o.piece) + Vector2(float(m[1]), float(m[2])))
	return o.piece


func entrer(o: Node) -> void:
	if partie._passe or partie.humain == null or partie.vue_haute:
		return
	var rang := ouvrir(o)
	if rang < 0:
		return
	partie.annuler_placement()
	var f: Array = conf()["fondu_s"]
	var but: Vector2 = carte().gen.porte(rang) - Vector2(0, float(conf()["porte"]["arrivee_px"]))
	var places := int(o.def.get("camp", {}).get("places", 1))
	await partie._traverser(but, "batiment_entre", "", float(f[0]), float(f[1]), places)


func sortir() -> void:
	if partie._passe or rang_ici() < 0:
		return
	partie.annuler_placement()
	var f: Array = conf()["fondu_s"]
	await partie._traverser(carte().position_dehors(partie.humain.position), "batiment_quitte", "", float(f[0]), float(f[1]))


## Chaque image : en marchant droit dans la porte d'une habitation, on entre ; de même pour en sortir.
func suivre() -> void:
	var h: Node2D = partie.humain
	if partie._passe or h == null or carte() == null or h.occupe():
		return
	var rang := rang_ici()
	if rang < 0:
		return
	carte().bientot = carte().position_dehors(h.position)      # le dehors reste prêt derrière la porte
	var d: Vector2 = h.position - carte().gen.porte(rang)
	if h.pousse.y > 0.5 and d.y >= -float(conf()["marche"]["profondeur_px"]) - float(conf()["porte"]["seuil_px"]) \
			and absf(d.x) <= float(conf()["porte"]["demi_largeur"]):
		sortir()


## Le personnage dirigé marche-t-il droit dans la porte de cette habitation ?
func devant_la_porte(o: Node, h: Node2D) -> bool:
	var m: Dictionary = conf()["marche"]
	var d: Vector2 = h.position - o.position - Vector2(porte_x(o), 0)
	return h.pousse.y < -0.7 and absf(d.x) <= float(m["demi_largeur_px"]) and d.y >= 0.0 \
		and d.y <= o.rayon_solide / 2.0 + float(m["profondeur_px"])


func porte_x(o: Node) -> float:
	var x := float(conf()["batiments"].get(str(o.def["id"]), {}).get("porte_x", 0))
	return -x if o.sprite != null and o.sprite.flip_h else x


## Tous ceux qui sont dans cette pièce se retrouvent devant sa porte.
func faire_sortir(rang: int) -> void:
	var k := 0
	for h in partie.humains.values():
		if is_instance_valid(h) and carte().gen.rang_interieur(h.position) == rang:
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
	if not Donnees.objets.get(str(r.get("place_objet", "")), {}).has("meuble"):
		return _mot("pas_ici")
	return str(carte().gen.piece(rang).get("sans", {}).get(str(r["id"]), ""))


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
	for q in [z.position, Vector2(z.end.x, z.position.y), Vector2(z.position.x, z.end.y), z.end, z.get_center()]:
		if not carte().gen.sol_piece(q, 1.0):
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
	var c := gen.piece(rang)
	var marge := float(conf()["marge_corps_px"])
	var libres := {}
	var ni := int(float(c["largeur"]) / 2.0 / PAS)
	for j in int(float(c["hauteur"]) / PAS) + 1:
		for i in range(-ni, ni + 1):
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
	var c: Dictionary = carte().gen.piece(rang)
	var porte: Vector2 = carte().gen.porte(rang)
	var points := []
	for j in range(0, int(c["hauteur"]) + 1, 5):
		for i in range(-int(c["largeur"]) / 2, int(c["largeur"]) / 2 + 1, 6):
			points.append(porte + Vector2(i, -j))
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
		Etat.refuser("Il manque : " + Etat.manquants(r["cout"]))
		return null
	Etat.retirer(r["cout"])
	var o: Node = carte().placer_objet(str(r["place_objet"]), p.round())
	_degager()
	Etat.signaler(str(r.get("evenement", "meuble_pose")))
	return o


func deplacer(o: Node, p: Vector2) -> bool:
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
	if Etat.invite:
		Etat.pour_hote.emit("reprendre_meuble", [carte().reference(o)], false)
		return
	if not est_meuble(o) or carte().gen.rang_interieur(o.position) < 0:
		return
	var rendu: Dictionary = recette_de(o).get("cout", {}).duplicate()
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


# ------------------------------------------------------------------ le bâtiment change ou disparaît
## Le bâtiment o prend la pièce de celui qu'il remplace. Ce qui ne tiendrait plus à sa place est rangé
## juste à côté.
func rendre_piece(o: Node, rang: int) -> void:
	if o == null or rang < 0 or rang >= carte().gen.interieurs.size():
		return
	o.piece = rang
	carte().gen.interieurs[rang]["id"] = o.def["id"]
	for m in meubles(rang):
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
	for m in dans(rang):
		var a: Dictionary = recette_de(m).get("cout", {}) if est_meuble(m) else m.contenu
		for id in a:
			rendu[id] = int(rendu.get(id, 0)) + int(a[id])
		if est_meuble(m) or not m.contenu.is_empty():
			carte().retirer_objet(m)
	if not rendu.is_empty() and not Etat.creatif:      # en créatif, rien ne coûte : rien à rendre
		var id := str(Donnees.camp.get("reserve", {}).get("ballot", "ballot"))
		carte().placer_objet(id, o.position + Vector2(0, 4)).contenu = rendu
