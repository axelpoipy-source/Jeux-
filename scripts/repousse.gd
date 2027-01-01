class_name Repousse
extends RefCounted
## Ce qu'on ramasse disparaît, puis revient ailleurs au fil des jours (demande d'Axel, 23/12). Réglages :
## data/repousse.json. Tenu par la carte (carte.repousse).
##
## Une fiche par place d'origine, quel que soit le nombre de récoltes : l'objet garde sa clé de naissance
## « souche » (morceau:rang) et chaque retour y ajoute son numéro (« 3:4:12~2 »). On tire toujours la
## nouvelle place autour de l'origine : le monde ne dérive pas et ne se vide ni ne se remplit.

const MARQUE := "~"

var carte: Node = null
## origine -> {id, x, y, b (biome), n (numéro du retour), du (instant où il pourra revenir, -1 : il est là),
## px, py (place du dernier), s (reste une souche ou un éboulis du dernier)}
var fiches: Dictionary = {}
var libres: Dictionary = {}          # cases dégagées par le joueur : rien n'y revient
var _changees: Dictionary = {}       # fiches à redire aux invités
var _attente: Dictionary = {}        # morceau de l'origine -> [origines] : ce qui doit revenir
var _la: Dictionary = {}             # morceau -> [origines] : ce qui est revenu, ou sa souche
var _essais: Dictionary = {}
var _tour := 0
static var _regles: Dictionary = {}  # id d'objet -> règle ({} : aucune)

const CASE_LIBRE := 16.0


func _init(k: Node) -> void:
	carte = k


static func conf() -> Dictionary:
	return Donnees.repousse


## La règle de cet objet, {} s'il n'est pas concerné.
static func regle(def: Dictionary) -> Dictionary:
	var id := str(def.get("id", ""))
	if not def.has("action"):
		return {}
	if not _regles.has(id):
		_regles[id] = _chercher_regle(id, str(def.get("categorie", "")), str(def.get("action", "")))
	return _regles[id]


static func _chercher_regle(id: String, cat: String, action: String) -> Dictionary:
	for r in conf().get("regles", []):
		if (id in r.get("ids", []) or cat != "" and cat in r.get("categories", [])) and action in r.get("actions", [action]):
			return r
	return {}


## Se récolte-t-il en un seul geste ? Un arbre s'abat et un rocher se casse, coup après coup.
static func d_un_coup(def: Dictionary) -> bool:
	return str(def.get("action", "")) in ["ramasser", "cueillir"] \
		and (str(def.get("categorie", "")) in conf().get("d_un_coup", []) or str(def.get("id", "")) in conf().get("d_un_coup", []) or not regle(def).is_empty())


static func origine(cle: String) -> String:
	return cle.get_slice(MARQUE, 0)


static func numero(cle: String) -> int:
	return int(cle.get_slice(MARQUE, 1)) if MARQUE in cle else 0


static func _cle(h: String, n: int) -> String:
	return h if n == 0 else h + MARQUE + str(n)


# ------------------------------------------------------------------ départ
## L'objet o vient d'être récolté : il reviendra. Vrai s'il doit disparaître tout entier, faux s'il laisse
## une souche ou un éboulis (que l'on peut encore dégager).
func partir(o: Node) -> bool:
	var cle: String = o.cle
	if cle == "":      # posé au départ de la partie, sans clé : sa place lui en donne une
		cle = "pose:%d:%d" % [int(o.position.x), int(o.position.y)]
	var trace := str(o.def.get("epuisement", {}).get("trace", "")) != ""
	noter_depart(cle, o.def, o.position, trace)
	return not trace


func noter_depart(cle: String, def: Dictionary, p: Vector2, souche: bool, delai := -1.0) -> void:
	var h := origine(cle)
	var n := numero(cle) + 1
	if fiches.has(h):
		_desindexer(h)
	else:
		fiches[h] = {"id": def["id"], "x": int(p.x), "y": int(p.y), "b": carte.biome_a(p)}
	var f: Dictionary = fiches[h]
	if delai < 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([Etat.graine, "repousse", h, n])
		var j: Array = regle(def)["jours"]
		delai = rng.randf_range(float(j[0]), float(j[1])) * float(Donnees.population["tribu"]["duree_jour_s"])
	f["n"] = n
	f["du"] = Etat.temps_jeu + delai
	f["px"] = int(p.x)
	f["py"] = int(p.y)
	f["s"] = souche
	_indexer(h)
	_changees[h] = true


## Un objet quitte la carte pour de bon (dégagé, fauché pour bâtir, souche arrachée) : sa place reste libre.
## Une souche arrachée n'empêche pas l'arbre de revenir ailleurs.
func oter(o: Node) -> void:
	if o.cle == "" or o.cle.begins_with("_"):
		return
	if not o.def.has("comportement"):
		libres[_case(o.position)] = true
	var h := origine(o.cle)
	var n := numero(o.cle)
	if n > 0:
		carte.etats.erase(o.cle)
	var f: Dictionary = fiches.get(h, {})
	if f.is_empty():
		return
	if attend(f):
		if n == int(f["n"]) - 1 and f["s"]:
			_desindexer(h)
			f["s"] = false
			_indexer(h)
			_changees[h] = true
	elif n == int(f["n"]):
		_desindexer(h)
		fiches.erase(h)
		_changees[h] = true


static func attend(f: Dictionary) -> bool:
	return float(f["du"]) >= 0.0


static func _case(p: Vector2) -> Vector2i:
	return Vector2i((p / CASE_LIBRE).floor())


# ------------------------------------------------------------------ morceaux de carte
func _indexer(h: String) -> void:
	var f: Dictionary = fiches[h]
	if attend(f):
		_attente.get_or_add(carte.morceau_de(Vector2(f["x"], f["y"])), []).append(h)
	if visible_en_place(f):
		_la.get_or_add(carte.morceau_de(Vector2(f["px"], f["py"])), []).append(h)


func _desindexer(h: String) -> void:
	var f: Dictionary = fiches[h]
	for e in [[_attente, Vector2(f["x"], f["y"])], [_la, Vector2(f["px"], f["py"])]]:
		var m: Vector2i = carte.morceau_de(e[1])
		if e[0].has(m):
			e[0][m].erase(h)
			if e[0][m].is_empty():
				e[0].erase(m)


## Un objet revenu (ou sa souche) se trouve-t-il à la place notée ? La souche du tout premier, elle, naît
## de la graine comme avant.
static func visible_en_place(f: Dictionary) -> bool:
	return not attend(f) or f["s"] and int(f["n"]) > 1


func _objet(h: String) -> Dictionary:
	var f: Dictionary = fiches[h]
	return {"id": f["id"], "cle": _cle(h, int(f["n"]) - (1 if attend(f) else 0)), "pos": Vector2(f["px"], f["py"])}


## Ce qui est revenu dans ce morceau, à poser avec ce qui y naît de la graine.
func du_morceau(m: Vector2i) -> Array:
	return _la.get(m, []).map(_objet)


## Partie d'avant le 23/12 : une chose déjà ramassée, qui restait dépouillée sur place ou n'aurait jamais
## repoussé, suit la nouvelle règle. Vrai si elle ne doit plus être posée.
func reprendre_ancien(o: Dictionary) -> bool:
	var cle: String = o["cle"]
	if Etat.invite or Etat.creatif or not carte.etats.has(cle) or fiches.has(origine(cle)):
		return false
	var e: Dictionary = carte.etats[cle]
	var def: Dictionary = carte.def_carte(o["id"])
	if not e.get("epuise", false) or def.has("comportement") or regle(def).is_empty():
		return false
	var trace := str(def.get("epuisement", {}).get("trace", "")) != ""
	var reste := float(e.get("repousse", 0.0))
	noter_depart(cle, def, o["pos"], trace, reste if reste > 0.0 else -1.0)
	if trace:
		return false
	carte.etats.erase(cle)
	carte.retires[cle] = true
	return true


# ------------------------------------------------------------------ retour
## Fait revenir au plus un objet, parmi ceux dont l'heure est venue près des joueurs. Un seul morceau de
## carte est regardé par image. Un invité attend ce que lui dit son hôte.
func avancer() -> bool:
	if Etat.invite or _attente.is_empty() or carte.morceaux.is_empty():
		return false
	_tour += 1
	var m: Vector2i = carte.morceaux.keys()[_tour % carte.morceaux.size()]
	for h in _attente.get(m, []):
		var f: Dictionary = fiches[h]
		if float(f["du"]) > Etat.temps_jeu or float(_essais.get(h, [0, 0.0])[1]) > Etat.temps_jeu:
			continue
		_essayer(h, f)
		return true
	return false


func _essayer(h: String, f: Dictionary) -> void:
	var def: Dictionary = carte.def_carte(f["id"])
	var essai := int(_essais.get(h, [0, 0.0])[0])
	_essais[h] = [essai + 1, Etat.temps_jeu + float(conf().get("retente_s", 20))]
	# à sa saison seulement : un buisson à baies revient avec ses baies
	if def.has("saisons_recolte") and not (Etat.saison().get("id", "") in def["saisons_recolte"]):
		_essais[h][0] = essai
		return
	var vieux := Vector2(f["px"], f["py"])
	# la vieille souche pourrit quand l'arbre suivant est grand : pas sous les yeux du joueur
	if f["s"] and _vue(f["id"], vieux):
		return
	var p := place(h, f, essai)
	if p == Vector2.INF:
		return
	_essais.erase(h)
	_desindexer(h)
	if f["s"]:
		_oter_souche(_cle(h, int(f["n"]) - 1), vieux)
	if not str(h).begins_with("pose:"):
		carte.retires[h] = true      # l'original ne renaîtra pas de la graine
	f["px"] = int(p.x)
	f["py"] = int(p.y)
	f["s"] = false
	f["du"] = -1.0
	_indexer(h)
	_changees[h] = true
	_poser(h)


func _poser(h: String) -> void:
	var f: Dictionary = fiches[h]
	var m: Vector2i = carte.morceau_de(Vector2(f["px"], f["py"]))
	if visible_en_place(f) and carte.morceaux.has(m):
		carte._poser(carte.morceaux[m], _objet(h))


func _oter_souche(cle: String, p: Vector2) -> void:
	carte.etats.erase(cle)
	for o in carte.morceaux.get(carte.morceau_de(p), {}).get("noeuds", []).duplicate():
		if is_instance_valid(o) and "cle" in o and o.cle == cle:
			carte.enlever(o)
	carte.effacer_restes(p)


## Une place pour cet objet autour de son origine, ou Vector2.INF.
func place(h: String, f: Dictionary, essai := 0) -> Vector2:
	var c := conf()
	var o := Vector2(f["x"], f["y"])
	var vieux := Vector2(f["px"], f["py"])
	var r: Array = c["rayon_px"]
	var r_max := minf(float(r[1]) + essai * float(c["rayon_pas_px"]), float(c["rayon_max_px"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Etat.graine, "place", h, f["n"], essai])
	var sol := _sol(o)
	for i in int(c["tirages"]):
		var p := (o + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(r[0]), r_max)).round()
		if p.distance_to(vieux) >= float(c["ecart_place_px"]) and _sol(p) == sol and convient(f["id"], p):
			return p
	return Vector2.INF


## Terrain, biome et bord de l'eau : ce qui doit être pareil là où l'objet revient ([] : morceau pas chargé).
func _sol(p: Vector2) -> Array:
	if not carte.morceaux.has(carte.morceau_de(p)):
		return []
	var i := roundi(p.x / carte.case_u)
	var j := roundi(p.y / carte.case_u)
	var s: Array = carte.sommet(i, j)
	var rive := false
	for dj in [-1, 0, 1]:
		for di in [-1, 0, 1]:
			rive = rive or carte.sommet(i + di, j + dj)[1] != 0
	return [s[0], s[2], rive]


## Cette place est-elle libre, au sec, loin du camp et hors de la vue des joueurs ? Du moins cher au plus cher.
func convient(id: String, p: Vector2) -> bool:
	var c := conf()
	var m: Vector2i = carte.morceau_de(p)
	if not carte.morceaux.has(m) or _vue(id, p) or _degagee(p) or carte.degage_a(p):
		return false
	for e in [Vector2.ZERO, Vector2(8, 0), Vector2(-8, 0), Vector2(0, -6), Vector2(0, 4)]:
		if carte.eau_a(p + e) != 0:
			return false
	if carte.vivant != null and carte.vivant.reserve(p) or carte.cite != null and (carte.cite.reserve(p) or carte.cite.dans_un_quartier(p)):
		return false
	var def: Dictionary = carte.def_carte(id)
	if carte.cite != null and carte.cite.diplomatie.caravanes.reserve(p, def):
		return false
	if Gisements.sous(carte, Rect2(p, Vector2.ZERO)) != null:
		return false
	var solides: Dictionary = Donnees.carte.get("peuplement", {}).get("solides", {})
	var large := float(def["sprite"]["cadre"][0])
	if not carte.libre(p, maxf(6.0, large * float(solides.get(def.get("categorie", ""), 0.0)))):
		return false
	var pres_du_camp := float(c["ecart_batiment_px"])
	var eg: Dictionary = Donnees.carte.get("peuplement", {}).get("ecart_grands", {})
	var ecart := float(Donnees.carte.get("peuplement", {}).get("ecart_min", 10))
	var petit: float = carte.ObjetCarte.PETIT
	var neuf := {"id": id, "pos": p}
	for q in carte.autour(p, 160.0):
		if q.def.has("comportement") or q.def.has("aquatique") or not q.visible and not Defrichage.souche(q):
			continue
		var d: float = p.distance_to(q.position)
		if q.cle == "" and (d < pres_du_camp + q.rayon_solide):
			return false
		if d < ecart + q.rayon_solide and (q.rayon_solide > 0.0 or q.def.has("action") and not q.def.get("a_defaut", false)):
			return false
		var autre := {"id": q.def["id"], "pos": q.position}
		var l := float(q.def.get("sprite", {}).get("cadre", [0, 0])[0])
		if large >= float(eg.get("largeur_min", 1e9)) and l >= float(eg.get("largeur_min", 1e9)) and d < maxf(large, l) * float(eg.get("facteur", 0.5)):
			return false
		if (large > petit or q.rayon_solide > 0.0) and l > petit and carte.gen.encastres(neuf, autre):
			return false
		# l'ordre des plans (generation.json « plans ») : aucune pierre par-dessus une plante, rien de caché derrière
		if _pierre(def) and not _pierre(q.def) and carte.gen.pierre_sur_plante(id, p, autre) \
				or _pierre(q.def) and not _pierre(def) and carte.gen.pierre_sur_plante(autre["id"], autre["pos"], neuf):
			return false
		if large <= petit and l > petit and q.position.y > p.y and carte.gen.boite(autre["id"], autre["pos"]).has_point(p - Vector2(0, 4)):
			return false
	return true


static func _pierre(def: Dictionary) -> bool:
	return def.has("minage") or str(def.get("categorie", "")) in Donnees.carte.get("plans", {}).get("pierres", [])


func _degagee(p: Vector2) -> bool:
	var r := float(conf()["libre_px"])
	var k := ceili(r / CASE_LIBRE)
	var c := _case(p)
	for dy in range(-k, k + 1):
		for dx in range(-k, k + 1):
			var q := c + Vector2i(dx, dy)
			if libres.has(q) and p.distance_to((Vector2(q) + Vector2(0.5, 0.5)) * CASE_LIBRE) < r:
				return true
	return false


## Un joueur verrait-il le dessin de cet objet posé en p ?
func _vue(id: String, p: Vector2) -> bool:
	if carte.montre(carte.gen.boite(id, p)):
		return true
	var r := float(conf()["joueur_px"])
	for h in carte.autres_joueurs():
		if h.position.distance_to(p) < 2.0 * r:      # son écran n'est pas connu ici
			return true
	return carte.heros != null and carte.heros.position.distance_to(p) < r


# ------------------------------------------------------------------ jouer à plusieurs, sauvegarde
## Fiches changées depuis le dernier appel (null : effacée), pour les invités.
func changements() -> Dictionary:
	var res := {}
	for h in _changees:
		res[h] = fiches[h].duplicate() if fiches.has(h) else null
	_changees.clear()
	return res


## Chez un invité : ce que dit l'hôte. L'objet précédent s'en va, le nouveau paraît.
func appliquer(d: Dictionary) -> void:
	for h in d:
		if fiches.has(h):
			var f: Dictionary = fiches[h]
			_desindexer(h)
			fiches.erase(h)
			if visible_en_place(f):
				_retirer_noeud(h, f, d[h])
		if d[h] is Dictionary:
			fiches[h] = d[h].duplicate()
			_indexer(h)
			if visible_en_place(fiches[h]) and not _pose(_objet(h)):
				_poser(h)


func _retirer_noeud(h: String, f: Dictionary, neuf) -> void:
	var cle := _cle(h, int(f["n"]) - (1 if attend(f) else 0))
	if neuf is Dictionary and visible_en_place(neuf) and _cle(h, int(neuf["n"]) - (1 if attend(neuf) else 0)) == cle:
		return      # le même objet, seulement abattu : sa souche reste
	_oter_souche(cle, Vector2(f["px"], f["py"]))


func _pose(o: Dictionary) -> bool:
	for q in carte.morceaux.get(carte.morceau_de(o["pos"]), {}).get("noeuds", []):
		if is_instance_valid(q) and "cle" in q and q.cle == o["cle"]:
			return true
	return false


func vers_dict() -> Dictionary:
	var l := []
	for c in libres:
		l.append([c.x, c.y])
	return {"fiches": fiches.duplicate(true), "libres": l}


func depuis_dict(d: Dictionary) -> void:
	fiches.clear()
	libres.clear()
	_attente.clear()
	_la.clear()
	_essais.clear()
	for h in d.get("fiches", {}):
		var f: Dictionary = d["fiches"][h]
		if Donnees.objets.has(f.get("id", "")):      # un objet retiré du jeu depuis la sauvegarde
			fiches[h] = f.duplicate()
			_indexer(h)
	for c in d.get("libres", []):
		libres[Vector2i(int(c[0]), int(c[1]))] = true
