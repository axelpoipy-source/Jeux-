class_name Marine
extends Node2D
## Le port de la cité et ses navires (demande d'Axel du 24/12, data/marine.json). Le port se pose sur une rive,
## même loin de la ville, et ne sert que si une route l'y relie. On y met en chantier des barques, qui pêchent
## d'elles-mêmes, et de grands navires d'époque, de commerce ou de guerre, que l'on arme de canons quand l'âge
## le permet. Le chemin sur l'eau vers chaque voisin est cherché ici une fois pour toutes.
## État : Etat.cite["marine"], sauvegardé avec la partie et envoyé aux invités. Dessin : scripts/flotte.gd.

signal change                         # un navire commandé, fini, armé, parti ou rentré

const Flotte := preload("res://scripts/flotte.gd")

var cite: Node2D = null
var partie: Node = null
var flotte: Node2D = null
var _quai: Dictionary = {}            # le ponton et ses mouillages, déduits de la place du port
var _de := Vector2.INF                # la place du port pour laquelle ils l'ont été
var _recherche: Souffle.Travail = null
var _lie := false
var _vu_a := -1.0                     # dernier relevé du lien avec la ville


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p
	flotte = Flotte.new()
	cite.add_child(flotte)
	flotte.configurer(self)
	cite.diplomatie.caravanes.porteurs["mer"] = self


static func conf() -> Dictionary:
	return Donnees.marine


static func type(id: String) -> Dictionary:
	for t in conf()["navires"]:
		if t["id"] == id:
			return t
	return {}


## La recette pose-t-elle un port ?
static func est(r: Dictionary) -> bool:
	return str(r.get("place_objet", "")) == str(conf()["port"]["objet"])


static func _maitrisee(id: String) -> bool:
	return Technologies.etat(id) == Technologies.MAITRISEE


static func _jour_s() -> float:
	return float(Donnees.population["tribu"]["duree_jour_s"])


func etat() -> Dictionary:
	if Etat.cite.is_empty():
		return {}
	if not Etat.cite.has("marine"):
		Etat.cite["marine"] = {"numero": 0, "navires": [], "lignes": {}, "de": []}
	return Etat.cite["marine"]


func navires() -> Array:
	return etat().get("navires", [])


func navire(k: int) -> Dictionary:
	for n in navires():
		if int(n["k"]) == k:
			return n
	return {}


static func fini(n: Dictionary) -> bool:
	return float(n["fait"]) >= 1.0


# ------------------------------------------------------------------ l'eau
## Un grand navire passe-t-il ici ? La petite rivière à gué ne porte personne.
static func navigable(carte: Node, p: Vector2) -> bool:
	if not carte.eau_bloque(p):
		return false
	var l := float(conf()["mer"]["large_u"])
	for d in [Vector2(l, l), Vector2(-l, l), Vector2(l, -l), Vector2(-l, -l)]:
		if not carte.eau_bloque(p + d):
			return false
	return true


static func _case(p: Vector2) -> Vector2i:
	return Vector2i((p / float(conf()["port"]["case_u"])).round())


static func _milieu(c: Vector2i) -> Vector2:
	return Vector2(c) * float(conf()["port"]["case_u"])


## De proche en proche sur l'eau depuis p : {case: case d'avant}, n cases au plus, à r unités au plus.
## Se partage entre les images quand un Souffle.Travail la mène.
static func inonder(carte: Node, p: Vector2, n: int, r := INF) -> Dictionary:
	var debut := _case(p)
	if not navigable(carte, _milieu(debut)):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if navigable(carte, _milieu(debut + d)):
				debut += d
				break
		if not navigable(carte, _milieu(debut)):
			return {}
	var vus := {debut: debut}
	var file := [debut]
	var i := 0
	while i < file.size() and file.size() < n:
		var c: Vector2i = file[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var v: Vector2i = c + d
			if vus.has(v) or _milieu(v).distance_to(p) > r or not navigable(carte, _milieu(v)) \
					or not carte.eau_bloque((_milieu(c) + _milieu(v)) * 0.5):
				continue
			vus[v] = c
			file.append(v)
		if Souffle.trop():
			await Souffle.pause()
	return vus


## Le chemin de la case c jusqu'au départ de la recherche, du départ vers c, adouci.
static func _chemin(carte: Node, vus: Dictionary, c: Vector2i, depuis: Vector2) -> PackedVector2Array:
	var brut := PackedVector2Array([_milieu(c)])
	while vus[c] != c:
		c = vus[c]
		brut.append(_milieu(c))
	brut.append(depuis)
	brut.reverse()
	# au plus droit : on saute les détours tant que l'eau est libre
	var droit := PackedVector2Array([brut[0]])
	var i := 0
	while i < brut.size() - 1:
		var j := mini(brut.size() - 1, i + 24)
		while j > i + 1 and not _libre(carte, brut[i], brut[j]):
			j -= 1
		droit.append(brut[j])
		i = j
		if Souffle.trop():
			await Souffle.pause()
	# des virages larges, jamais des coudes ; un virage qui mordrait sur la rive se resserre
	for tour in 2:
		var doux := PackedVector2Array([droit[0]])
		for k in range(1, droit.size() - 1):
			var coupe := 0.3
			while coupe > 0.03:
				var a := droit[k] + (droit[k - 1] - droit[k]).limit_length(minf(90.0, droit[k].distance_to(droit[k - 1]) * coupe))
				var b := droit[k] + (droit[k + 1] - droit[k]).limit_length(minf(90.0, droit[k].distance_to(droit[k + 1]) * coupe))
				if _au_mouille(carte, a, b):
					doux.append_array([a, b])
					break
				coupe *= 0.5
			if coupe <= 0.03:
				doux.append(droit[k])
			if Souffle.trop():
				await Souffle.pause()
		doux.append(droit[-1])
		droit = doux
	return droit


static func _libre(carte: Node, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 24.0)
	for i in range(1, n):
		if not navigable(carte, a.lerp(b, float(i) / n)):
			return false
	return _au_mouille(carte, a, b)


## La coque reste-t-elle sur l'eau de a à b ?
static func _au_mouille(carte: Node, a: Vector2, b: Vector2) -> bool:
	var n := maxi(ceili(a.distance_to(b) / 8.0), 1)
	return range(n + 1).all(func(i): return carte.eau_bloque(a.lerp(b, float(i) / n)))


# ------------------------------------------------------------------ poser le port
## Le ponton d'un port posé en p : {"a": sur la rive, "b": au bout, "d": son sens}, ou {} si l'eau est trop loin.
static func ponton(carte: Node, p: Vector2) -> Dictionary:
	var c: Dictionary = conf()["port"]
	var n: int = Donnees.pont_pieces["sens"].size() * 2
	var mieux := {}
	var note := INF
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		var t := 0.0
		while t <= float(c["rive_u"]) and carte.eau_a(p + d * t) == 0:
			t += 8.0
		if t < 8.0 or t > float(c["rive_u"]) or not carte.eau_bloque(p + d * (t + 8.0)):
			continue
		while carte.eau_a(p + d * (t - 1.0)) != 0:
			t -= 1.0
		var long := 0.0             # de l'eau libre tout du long, et de quoi manœuvrer au bout
		var veut := float(c["ponton_u"][1])
		while long < veut + 70.0 and carte.eau_bloque(p + d * (t + long + 10.0)) \
				and carte.eau_bloque(p + d * (t + long + 10.0) + d.orthogonal() * 14.0) and carte.eau_bloque(p + d * (t + long + 10.0) - d.orthogonal() * 14.0):
			long += 10.0
		long = floorf((long - 60.0) / 16.0) * 16.0
		if long < float(c["ponton_u"][0]) - 16.0:
			continue
		long = minf(long, veut)
		# au plus court, et plutôt devant l'entrepôt que caché derrière lui
		var s := t - long * 0.5 + (60.0 if d.y < -0.4 else 0.0)
		if s < note:
			note = s
			mieux = {"a": p + d * (t - 7.0), "b": p + d * (t - 7.0 + long), "d": d}
	return mieux


## Peut-on y faire un port ? {"ok", "raison", et le ponton}
static func place_valide(carte: Node, p: Vector2) -> Dictionary:
	var q := ponton(carte, p)
	if q.is_empty():
		return {"ok": false, "raison": str(conf()["refus"]["eau_loin"])}
	var au_large: Vector2 = q["b"] + q["d"] * 40.0
	if not _assez_grande(carte, au_large):
		return {"ok": false, "raison": str(conf()["refus"]["eau_petite"])}
	q.merge({"ok": true, "raison": ""})
	return q


static var _grandes: Dictionary = {}      # case -> l'eau y est-elle assez grande (le plan suit le doigt : on ne refait pas le tour)


static func _assez_grande(carte: Node, p: Vector2) -> bool:
	var cle := [Etat.graine, _case(p)]
	if not _grandes.has(cle):
		if _grandes.size() > 400:
			_grandes.clear()
		var n := int(conf()["port"]["cases_min"])
		var vus: Dictionary = Souffle.d_une_traite(func(): return _compter_les_cases(carte, p, n))
		_grandes[cle] = vus.size() >= n
	return _grandes[cle]


## Comme inonder, d'une traite et sans attendre personne.
static func _compter_les_cases(carte: Node, p: Vector2, n: int) -> Dictionary:
	var debut := _case(p)
	var vus := {debut: true}
	var file := [debut]
	var i := 0
	while i < file.size() and vus.size() < n:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = file[i] + d
			if not vus.has(v) and navigable(carte, _milieu(v)):
				vus[v] = true
				file.append(v)
		i += 1
	return vus


## Où tenir d'abord le plan : la rive la plus proche du feu où le port tient, ou NAN. Les mares et les petits
## lacs en chemin ne comptent pas : on cherche plus loin, jusqu'à loin_max_u.
static func proposer(camp: Node, r: Dictionary, de: Vector2) -> Vector2:
	var carte: Node = camp.partie.monde
	var c: Dictionary = conf()["port"]
	var eaux := {}                 # case -> cette eau est-elle assez grande
	var essais := 0
	var d := 160.0
	while d <= float(c["loin_max_u"]):
		var n := int(TAU * d / maxf(90.0, d * 0.09))      # au loin, une rive en vaut une autre : on regarde moins serré
		for i in n:
			var eau := (de + Vector2.from_angle(TAU * i / n) * d).round()
			if not carte.eau_bloque(eau) or not _grande_eau(carte, eau, eaux):
				continue
			var ici := 0
			for k in 12:
				for e in [110.0, 150.0]:
					var p: Vector2 = (eau + Vector2.from_angle(PI * 1.5 + PI * (k / 2 + 1) / 6.0 * (1 if k % 2 == 0 else -1)) * e).round()
					if ici >= int(c["essais_rive"]) or carte.eau_a(p) != 0 or camp.dans_l_eau(r, p) or ponton(carte, p).is_empty():
						continue
					essais += 1
					ici += 1
					if camp.place_valide(r, p)["ok"]:
						return p
					if essais > int(c["essais_max"]):
						return Vector2(NAN, NAN)
		d += clampf(d * 0.06, 70.0, 110.0)
	return Vector2(NAN, NAN)


## L'eau en p est-elle assez grande pour un port ? Une eau n'est mesurée qu'une fois : tout ce qu'on en a vu est retenu.
static func _grande_eau(carte: Node, p: Vector2, eaux: Dictionary) -> bool:
	var ici := _case(p)
	for y in range(-1, 2):
		for x in range(-1, 2):
			var c := ici + Vector2i(x, y)
			if not eaux.has(c):
				if not navigable(carte, _milieu(c)):
					eaux[c] = false
					continue
				var n := int(conf()["port"]["cases_min"])
				var vus := _compter_les_cases(carte, _milieu(c), n)
				for v in vus:
					eaux[v] = vus.size() >= n
			if eaux[c]:
				return true
	return false


# ------------------------------------------------------------------ le port
## L'objet du port fini, ou null.
func port() -> Node:
	for o in partie.monde.places:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.def.get("id", "") == str(conf()["port"]["objet"]):
			return o
	return null


func chantier_du_port() -> Node:
	for o in partie.camp.chantiers():
		if est(partie.camp.recette(str(o.chantier["recette"]))):
			return o
	return null


## Le ponton et ses mouillages : {"a", "b", "d", "grands": [[place, cap]…], "petits": […], "coins": lieux de pêche}.
func quai() -> Dictionary:
	var o := port()
	if o == null:
		_quai = {}
		_de = Vector2.INF
		return _quai
	if o.position == _de and not _quai.is_empty():
		return _quai
	_de = o.position
	_quai = ponton(cite.carte, _de)
	if not _quai.is_empty():
		_mouiller()
	cite.carte.quais = [[_quai["a"], _quai["b"]]] if not _quai.is_empty() else []
	return _quai


## Où tient chaque navire : le long du ponton d'abord, puis à l'ancre, au plus près, sans que deux se touchent.
func _mouiller() -> void:
	var c: Dictionary = conf()["port"]
	var a: Vector2 = _quai["a"]
	var b: Vector2 = _quai["b"]
	var d: Vector2 = _quai["d"]
	var n := d.orthogonal()
	var pris := [[a, b, 11.0]]                     # ce qui est déjà pris : [bout, bout, demi-largeur]
	_quai["grands"] = []
	_quai["petits"] = []
	var essayer := func(p: Vector2, cap: float, demi_l: float, demi_b: float, ou: String, large := 6.0) -> bool:
		var v := Vector2.from_angle(cap)
		var deux := [p - v * (demi_l - demi_b), p + v * (demi_l - demi_b), demi_b]
		for i in 5:
			var q: Vector2 = deux[0].lerp(deux[1], i / 4.0)
			if not cite.carte.eau_bloque(q) or not cite.carte.eau_bloque(q + v.orthogonal() * demi_b * 0.8) or not cite.carte.eau_bloque(q - v.orthogonal() * demi_b * 0.8):
				return false
		var sortie := b + d * 34.0                 # rien ne barre l'eau d'ici au large
		var avance := p + v * 26.0
		for i in ceili(avance.distance_to(sortie) / 4.0):
			if not cite.carte.eau_bloque(avance.move_toward(sortie, i * 4.0)):
				return false
		if ou == "grands":                         # personne ne ferme la sortie du ponton
			var g := Geometry2D.get_closest_points_between_segments(deux[0], deux[1], b, b + d * 240.0)
			if g[0].distance_to(g[1]) < demi_b + 16.0:
				return false
		for x in pris:
			var l := Geometry2D.get_closest_points_between_segments(deux[0], deux[1], x[0], x[1])
			if l[0].distance_to(l[1]) < demi_b + x[2] + (large if x[2] != 11.0 else 5.0):
				return false
		pris.append(deux)
		_quai[ou].append([p.round(), cap])
		return true
	var sens := d.angle()
	for cote in [1.0, -1.0]:
		for long in [0.0, 24.0, 48.0, 72.0]:       # à couple du ponton, la proue vers le large
			if essayer.call(b + d * (long - 10.0) + n * cote * 48.0, sens, 112.0, 31.0, "grands"):
				break
	for cote in [1.0, -1.0]:
		for long in [30.0, 50.0, 70.0, 90.0]:
			if _quai["petits"].size() < 2 and essayer.call(a + d * long + n * cote * 26.0, sens, 31.0, 10.0, "petits"):
				break
	var pas := 28.0
	var points := []
	for i in range(-18, 19):
		for j in range(-18, 19):
			var p := b + Vector2(i, j) * pas
			if p.distance_to(b) < float(c["mouillage_u"]) and cite.carte.eau_bloque(p):
				points.append(p)
	points.sort_custom(func(p, q): return p.distance_squared_to(b) < q.distance_squared_to(b))
	for large in [float(c["entre_u"]), 6.0]:       # bien à l'aise d'abord, plus serrés si l'eau manque
		for p in points:
			if _quai["grands"].size() < int(c["grands"]):
				for k in [0, 1, -1, 2, -2, 3]:
					if essayer.call(p, sens + k * PI / 6.0, 112.0, 31.0, "grands", large):
						break
	for p in points:
		if _quai["petits"].size() < int(c["petits"]):
			for k in [0, 2, -2]:
				if essayer.call(p, sens + k * PI / 6.0, 31.0, 11.0, "petits"):
					break
	# les coins de pêche, avec leur chemin depuis le bout du ponton, puis depuis chaque barque, au large des autres coques
	var large: Vector2 = b + d * 34.0
	_quai["coins"] = _coins(large, b, [])
	for x in _quai["petits"]:
		var devant: Vector2 = x[0] + Vector2.from_angle(x[1]) * 26.0
		var autres: Array = pris.filter(func(q): return q[2] > 11.0) + [pris[0]]
		x.append([])
		for ecart in [15.0, 13.0, 10.5]:       # large d'abord ; serrée entre deux coques, elle sort au plus juste
			if x[2].is_empty():
				x[2] = _coins(devant, b, autres, ecart)


## Les lieux de pêche qu'on atteint depuis p sans toucher aucun de ces navires : un chemin chacun.
func _coins(p: Vector2, b: Vector2, coques: Array, ecart := 13.0) -> Array:
	var pe: Dictionary = conf()["peche"]
	var pas := float(conf()["port"]["case_u"]) * (1.0 if coques.is_empty() else 0.5)      # entre les coques, un pas plus fin
	var vus: Dictionary = Souffle.d_une_traite(func(): return _voisines(p, int(pe["cases"]) * (1 if coques.is_empty() else 3), float(pe["loin_u"][1]), coques, pas, ecart))
	var cases: Array = vus.keys().filter(func(x): return (Vector2(x) * pas).distance_to(b) > float(pe["loin_u"][0]))
	var res := []
	for i in mini(16, cases.size()):
		var k: int = i * cases.size() / mini(16, cases.size())
		var chemin: PackedVector2Array = Souffle.d_une_traite(func(): return _chemin_direct(vus, cases[k], p, pas))
		res.append(chemin)
	return res


func _voisines(p: Vector2, n: int, r: float, coques: Array, pas: float, ecart: float) -> Dictionary:
	var debut := Vector2i((p / pas).round())
	var vus := {debut: debut}
	var file := [debut]
	var i := 0
	while i < file.size() and file.size() < n:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var v: Vector2i = file[i] + d
			if not vus.has(v) and (Vector2(v) * pas).distance_to(p) <= r and navigable(cite.carte, (Vector2(v) * pas)) \
					and coques.all(func(x): return Geometry2D.get_closest_point_to_segment((Vector2(v) * pas), x[0], x[1]).distance_to((Vector2(v) * pas)) > x[2] + ecart):
				vus[v] = file[i]
				file.append(v)
		i += 1
	return vus


func _chemin_direct(vus: Dictionary, c: Vector2i, depuis: Vector2, pas: float) -> PackedVector2Array:
	var res := PackedVector2Array([(Vector2(c) * pas)])
	while vus[c] != c:
		c = vus[c]
		res.append((Vector2(c) * pas))
	res.append(depuis)
	res.reverse()
	return cite.adoucir(res, 2000.0)


# ------------------------------------------------------------------ la route du port
## Le port est-il relié à la ville par des routes finies ?
func relie() -> bool:
	if Etat.creatif:
		return port() != null
	if _vu_a >= 0.0 and absf(Etat.temps_jeu - _vu_a) < 1.0:
		return _lie
	_vu_a = Etat.temps_jeu
	_lie = false
	var o := port()
	if o == null:
		return false
	var c: Dictionary = conf()["port"]
	var bouts := PackedVector2Array([o.position])
	var ville := PackedVector2Array([cite.centre()])
	for k in cite._rues:
		ville.append_array(cite._rues[k].tous_les_points())
	var restent: Array = cite.routes.toutes().filter(func(r): return cite.routes.finie(r)).map(func(r): return cite.trait_de(r))
	var pres := func(pts: PackedVector2Array, autres: PackedVector2Array, d: float) -> bool:
		for p in pts:
			for q in autres:
				if absf(p.x - q.x) <= d and absf(p.y - q.y) <= d and p.distance_to(q) <= d:
					return true
		return false
	var bouge := true
	while bouge:
		bouge = false
		if pres.call(bouts, ville, float(c["relie_ville_u"])):
			_lie = true
			return true
		for r in restent.duplicate():
			if pres.call(bouts, r, float(c["relie_u"])):
				bouts.append_array(r)
				restent.erase(r)
				bouge = true
	return false


# ------------------------------------------------------------------ les lignes vers les voisins
## Le chemin sur l'eau du bout du ponton jusque chez ce voisin ; vide s'il n'y en a pas (ou pas encore trouvé).
func ligne(cle: String) -> PackedVector2Array:
	var plat: Array = etat().get("lignes", {}).get(cle, [])
	var res := PackedVector2Array()
	for i in range(0, plat.size(), 2):
		res.append(Vector2(float(plat[i]), float(plat[i + 1])))
	return res


func cherchee(cle: String) -> bool:
	return etat().get("lignes", {}).has(cle)


## Les marins reconnaissent les côtes : une seule recherche sert pour tous les voisins, quelques millisecondes
## par image, et seulement quand le port est neuf ou qu'un voisin vient d'être connu.
func _process(_delta: float) -> void:
	if cite == null or cite.carte == null or Etat.invite or not cite.existe() or not Etat.vivant:
		return
	if _recherche != null:
		if cite.carte._calcul == null and _recherche.avancer(float(conf()["mer"]["ms"])):
			for cle in _recherche.resultat:
				etat()["lignes"][cle] = _recherche.resultat[cle]
			_recherche = null
			change.emit()
		return
	if Engine.get_process_frames() % 30 != 0 or port() == null or quai().is_empty():
		return
	var ici := [_de.x, _de.y]
	if etat()["de"] != ici:
		etat()["de"] = ici
		etat()["lignes"] = {}
	var a_faire: Array = cite.diplomatie.voisins().keys().filter(func(cle): return not cherchee(cle))
	if not a_faire.is_empty():
		_recherche = Souffle.Travail.new(_chercher.bind(a_faire))


func _chercher(cles: Array) -> Dictionary:
	var m: Dictionary = conf()["mer"]
	var depart: Vector2 = quai()["b"] + quai()["d"] * 34.0
	var vus: Dictionary = await inonder(cite.carte, depart, int(m["cases_max"]), float(m["portee_u"]))
	var res := {}
	for cle in cles:
		var v: Dictionary = cite.diplomatie.voisin(cle)
		var but := Vector2(float(v["x"]), float(v["y"]))
		var mieux := Vector2i.MAX
		for c in vus:
			if mieux == Vector2i.MAX or _milieu(c).distance_squared_to(but) < _milieu(mieux).distance_squared_to(but):
				mieux = c
		res[cle] = []
		if mieux == Vector2i.MAX or _milieu(mieux).distance_to(but) > float(m["accostage_u"]):
			continue
		var pts: PackedVector2Array = await _chemin(cite.carte, vus, mieux, depart)
		for p in pts:
			res[cle].append_array([roundi(p.x), roundi(p.y)])
		if Souffle.trop():
			await Souffle.pause()
	return res


static func longueur(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l


## Le point à la distance l du début du chemin.
static func a_mi_chemin(pts: PackedVector2Array, l: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	if l <= 0.0:
		return pts[0]
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		if l <= d:
			return pts[i - 1].lerp(pts[i], l / maxf(d, 0.001))
		l -= d
	return pts[-1]


# ------------------------------------------------------------------ les navires
func types_connus() -> Array:
	return conf()["navires"].filter(func(t): return _maitrisee(t["technologie"]))


## Combien de marins demandent les navires finis : autant de places de travail (cite.postes).
func postes() -> int:
	var n := 0
	for x in navires():
		if fini(x):
			n += int(type(x["t"])["equipage"])
	return n if port() != null else 0


## Part des équipages qui est vraiment là, de 0 à 1.
func equipage() -> float:
	var p := postes()
	return 1.0 if p == 0 or Etat.creatif else clampf(float(cite.metiers().get("marin", 0)) / p, 0.0, 1.0)


## Ce navire est-il parti chez un voisin ?
func en_voyage(n: Dictionary) -> Dictionary:
	for x in cite.diplomatie.etat().get("envois", []):
		if int(n["k"]) in x.get("navires", []).map(func(k): return int(k)):
			return x
	return {}


func a_quai() -> Array:
	return navires().filter(func(n): return fini(n) and str(type(n["t"])["genre"]) != "peche" and en_voyage(n).is_empty())


static func manque_de(cite_: Node, cout: Dictionary) -> Array:
	return [] if Etat.creatif else cout.keys().filter(func(m): return cite_.perils.a_de_quoi(m) < int(cout[m]))


## Pourquoi on ne peut pas mettre ce navire en chantier, ou "". Pour un voisin (« 3:-2 ») : pourquoi l'on ne peut
## pas y aller par la mer (porteur « mer » de scripts/caravanes.gd).
func refus(id: String) -> String:
	if id.contains(":"):
		return refus_de_partir(id)
	var t := type(id)
	var r: Dictionary = conf()["refus"]
	if port() == null or t.is_empty():
		return str(r["port"])
	if not _maitrisee(t["technologie"]):
		return str(r["savoir"]) % str(Donnees.technologies_par_id[t["technologie"]]["nom"])
	if not relie():
		return str(r["relie"])
	var ou := "petits" if t["genre"] == "peche" else "grands"
	var deja := navires().filter(func(n): return (type(n["t"])["genre"] == "peche") == (t["genre"] == "peche")).size()
	if deja >= quai().get(ou, []).size():
		return str(r["place"])
	var manque := manque_de(cite, t["cout"])
	if not manque.is_empty():
		return str(r["manque"]) % ", ".join(manque.map(func(m): return Donnees.nom_ressource(m)))
	return ""


func refus_canons(n: Dictionary) -> String:
	var r: Dictionary = conf()["refus"]
	var t := type(str(n.get("t", "")))
	if not t.has("canons"):
		return str(r["sans_sabords"])
	if n.get("canons", false):
		return str(r["arme"])
	if not fini(n):
		return str(r["chantier"])
	if not _maitrisee(conf()["canons"]["technologie"]):
		return str(r["savoir"]) % str(Donnees.technologies_par_id[conf()["canons"]["technologie"]]["nom"])
	if not en_voyage(n).is_empty():
		return str(r["dehors"])
	var manque := manque_de(cite, t["canons"]["cout"])
	if not manque.is_empty():
		return str(r["manque"]) % ", ".join(manque.map(func(m): return Donnees.nom_ressource(m)))
	return ""


func _payer(cout: Dictionary) -> void:
	if Etat.creatif:
		return
	for m in cout:
		for i in int(cout[m]):
			cite._puiser(m)


## Les ordres donnés au port, d'ici ou par un invité : « construire » un type, « canons » ou « retirer » pour le navire k.
func ordonner(quoi: String, k: int, id := "") -> bool:
	match quoi:
		"construire":
			if refus(id) != "":
				return false
		"canons":
			if navire(k).is_empty() or refus_canons(navire(k)) != "":
				return false
		"retirer":
			if navire(k).is_empty() or not en_voyage(navire(k)).is_empty():
				return false
		_:
			return false
	if Etat.invite:
		Etat.pour_hote.emit("marine", [quoi, k, id], false)
		return true
	match quoi:
		"construire":
			_payer(type(id)["cout"])
			etat()["numero"] = int(etat()["numero"]) + 1
			navires().append({"k": int(etat()["numero"]), "t": id, "fait": 1.0 if Etat.creatif else 0.0, "canons": false, "a": _place_libre(id)})
			if Etat.creatif:
				_lancer(navires()[-1])
		"canons":
			_payer(type(navire(k)["t"])["canons"]["cout"])
			navire(k)["canons"] = true
			Etat.signaler("navire_arme")
		"retirer":
			navires().erase(navire(k))
	cite._memo.clear()
	change.emit()
	return true


## Le numéro du mouillage qu'il gardera.
func _place_libre(id: String) -> int:
	var petit: bool = type(id)["genre"] == "peche"
	var pris := navires().filter(func(n): return (type(n["t"])["genre"] == "peche") == petit).map(func(n): return int(n["a"]))
	var i := 0
	while i in pris:
		i += 1
	return i


func mouillage(n: Dictionary) -> Array:
	var l: Array = quai().get("petits" if type(n["t"])["genre"] == "peche" else "grands", [])
	return l[int(n["a"]) % l.size()] if not l.is_empty() else []


func _lancer(n: Dictionary) -> void:
	Etat.signaler("navire_lance")
	Sons.moment("mise_a_l_eau", quai().get("b", cite.centre()))
	Etat.signaler("navire_lance_" + str(n["t"]))


# ------------------------------------------------------------------ le temps
func compter(dj: float) -> void:
	if port() == null or not relie():
		return
	for n in navires():                      # un navire à la fois sur cale
		if not fini(n):
			n["fait"] = minf(1.0, float(n["fait"]) + dj / float(type(n["t"])["jours"]) * cite.regne.effet("chantier"))
			if fini(n):
				cite._memo.clear()
				_lancer(n)
				cite.prevenir(str(conf()["messages"]["lance"]) % str(type(n["t"])["nom"]))
				change.emit()
			break


## Ce que les barques rapportent chaque jour, en rations.
func rations_par_jour() -> float:
	if navires().is_empty() or port() == null or not relie():
		return 0.0
	var r := 0.0
	for n in navires():
		if fini(n):
			r += float(type(n["t"]).get("rations", 0.0))
	return r * equipage()


## Où en est cette barque : {"p", "cap", "peche": vrai si les filets sont à l'eau, "quai": vrai si elle est amarrée}.
## Tout découle de l'heure : rien à garder, et chacun voit la même chose.
func sortie(n: Dictionary) -> Dictionary:
	var m := mouillage(n)
	var coins: Array = quai().get("coins", [])
	if m.is_empty():
		return {}
	var c: Dictionary = conf()["peche"]
	var tour := float(c["tour_s"])
	var h := hash([Etat.graine, "barque", int(n["k"])])
	var t := Etat.temps_jeu + float(h % 1000) / 1000.0 * tour
	var amarree := {"p": m[0], "cap": m[1], "peche": false, "quai": true}
	if m.size() > 2 and not m[2].is_empty():
		coins = m[2]
	if coins.is_empty() or not fini(n) or not relie() or equipage() <= 0.0:
		return amarree
	var u := fposmod(t, tour)
	var chemin := PackedVector2Array([m[0], m[0] + Vector2.from_angle(m[1]) * 26.0])
	chemin.append_array(coins[posmod(hash([h, floori(t / tour)]), coins.size())])
	var long := longueur(chemin)
	var aller := (tour - float(c["pose_s"]) - float(c["repos_s"])) / 2.0
	u -= float(c["repos_s"])
	if u < 0.0:
		return amarree
	if u < aller:
		return _en_route(chemin, long * smoothstep(0.0, 1.0, u / aller), 1.0)
	u -= aller
	if u < float(c["pose_s"]):
		var r := _en_route(chemin, long, 1.0)
		r["peche"] = true
		return r
	u -= float(c["pose_s"])
	return _en_route(chemin, long * (1.0 - smoothstep(0.0, 1.0, u / aller)), -1.0)


## Un navire à la distance l de son chemin, tourné dans le sens de sa marche.
static func _en_route(pts: PackedVector2Array, l: float, sens: float) -> Dictionary:
	var a := a_mi_chemin(pts, l - 14.0)
	var b := a_mi_chemin(pts, l + 14.0)
	return {"p": a_mi_chemin(pts, l), "cap": ((b - a) * sens).angle(), "peche": false, "quai": false}


# ------------------------------------------------------------------ par la mer (porteur « mer » de scripts/caravanes.gd)
## Le choix « par la mer » paraît dès qu'on a un grand navire et que l'eau mène chez eux.
func propose(cle: String) -> bool:
	return port() != null and navires().any(func(n): return fini(n) and str(type(n["t"])["genre"]) != "peche") \
		and (not cherchee(cle) or not ligne(cle).is_empty())


func itineraire(cle: String) -> Dictionary:
	var pts := ligne(cle)
	return {"etat": "cherche" if not cherchee(cle) else "aucun" if pts.is_empty() else "pret", "pts": pts, "longueur": longueur(pts), "gues": []}


## Pourquoi aucun navire ne peut partir vers eux, ou "".
func refus_de_partir(cle: String) -> String:
	var r: Dictionary = conf()["refus"]
	if port() == null:
		return str(r["port"])
	if not relie():
		return str(r["relie"])
	if not cherchee(cle):
		return str(r["cherche"])
	if ligne(cle).is_empty():
		return str(r["terre"])
	if a_quai().is_empty():
		return str(r["en_mer" if navires().any(func(n): return not en_voyage(n).is_empty()) else "sans_navire"])
	if equipage() < float(conf()["voyage"]["equipage_min"]):
		return str(r["equipage"])
	return ""


## Une attaque par la mer : dès que les voisins savent construire des navires de guerre.
func peut_venir(cle: String) -> bool:
	return peut_visiter(cle) and _maitrisee(conf()["guerre"]["technologie"])


func peut_visiter(cle: String) -> bool:
	return port() != null and relie() and not ligne(cle).is_empty()


## Les n plus grandes cales à quai.
func _marchands(n: int) -> Array:
	var l := a_quai()
	l.sort_custom(func(a, b): return [int(type(a["t"])["soute"]), int(b["k"])] > [int(type(b["t"])["soute"]), int(a["k"])])
	return l.slice(0, n)


## Les plus forts d'abord, jusqu'à porter tous les soldats.
func _de_guerre(soldats: int) -> Array:
	var l := a_quai()
	l.sort_custom(func(a, b): return [_force_de(a), int(b["k"])] > [_force_de(b), int(a["k"])])
	var res := []
	var place := 0
	for n in l:
		if place >= soldats and not res.is_empty():
			break
		res.append(n)
		place += int(type(n["t"])["troupe"])
	return res


func _choisis(o: Dictionary) -> Array:
	if o.get("vient", false):
		return []
	return _de_guerre(int(o["soldats"])) if o.has("soldats") else _marchands(int(o.get("chars", 1)))


## On va au pas du plus lent.
func vitesse(o := {}) -> float:
	var v := INF
	for n in _choisis(o):
		v = minf(v, float(type(n["t"])["vitesse_u_s"]))
	return v if v < INF else float(type(_selon(conf()["voyage"]["visites"]["types"])["t"])["vitesse_u_s"])


func charge(n: int) -> int:
	return _marchands(n).reduce(func(s, x): return s + int(type(x["t"])["soute"]), 0)


func nombre_max() -> int:
	return mini(a_quai().size(), int(conf()["voyage"]["navires_max"]))


func troupe_max() -> int:
	return a_quai().reduce(func(s, x): return s + int(type(x["t"])["troupe"]), 0)


func equiper(_cle: String, o: Dictionary) -> Dictionary:
	if o.get("vient", false):
		return {"navire": str(_selon(conf()["voyage"]["visites"]["types"])["t"])}
	return {"navires": _choisis(o).map(func(n): return int(n["k"]))}


func charge_de_visite() -> int:
	return mini(int(type(_selon(conf()["voyage"]["visites"]["types"])["t"])["soute"]), int(conf()["voyage"]["visites"]["charge_max"]))


## Le premier de la liste dont le savoir est maîtrisé.
static func _selon(liste: Array) -> Dictionary:
	for x in liste:
		if not x.has("technologie") or _maitrisee(x["technologie"]):
			return x
	return liste[-1]


func _force_de(n: Dictionary) -> float:
	var t := type(n["t"])
	return float(t.get("force", 0)) + (float(t["canons"]["force"]) if n.get("canons", false) else 0.0)


## Ce que valent au combat les navires de cet envoi.
func force(x: Dictionary) -> float:
	var f := 0.0
	for k in x.get("navires", []):
		f += _force_de(navire(int(k)))
	return f * equipage()


## Le même, avant de partir avec n soldats.
func force_pour(n: int) -> float:
	return _de_guerre(n).reduce(func(s, x): return s + _force_de(x), 0.0) * equipage()


func force_au_port() -> float:
	return a_quai().reduce(func(s, x): return s + _force_de(x), 0.0) * equipage()


## La scène se joue dans scripts/flotte.gd, qui se sert elle-même.
func montrer(_envois: Array) -> void:
	pass


# ------------------------------------------------------------------ la bataille sur l'eau
## Notre flotte a débarqué ses soldats : ses canons battent la ville, et une défaite peut coûter un navire.
func apres_la_bataille(x: Dictionary, gagne: bool) -> void:
	if x["navires"].any(func(k): return navire(int(k)).get("canons", false)):
		x["halte"] = float(conf()["guerre"]["bombarde_s"])
	if gagne or x["navires"].size() < 2:
		return
	var rng: RandomNumberGenerator = cite.diplomatie._hasard(["naufrage", int(x["k"])])
	if rng.randf() < float(conf()["guerre"]["coule"]):
		var perdu := navire(int(x["navires"][-1]))
		_sombrer(perdu)
		x["navires"].pop_back()
		_perdre(perdu)
		cite.prevenir(str(conf()["guerre"]["coule_nous"]) % str(type(perdu["t"])["nom"]))


## La bataille devant le port est finie : ce qu'elle a coulé, dit en quelques mots. Jamais notre dernier navire.
func apres_le_combat(a: Dictionary, gagne: bool) -> String:
	var g: Dictionary = conf()["guerre"]
	if gagne:
		if force_au_port() <= 0.0:
			return ""
		a["coule"] = 0
		var ancre: Array = flotte._ancrages(a)
		if not ancre.is_empty():
			var leur := _selon(g["types"])
			couler(str(leur["t"]), leur.get("canons", false), ancre[0][0], ancre[0][1], int(cite.diplomatie.voisin(a["v"]).get("blason", 0)))
		return " " + str(g["coule_eux"])
	var rng: RandomNumberGenerator = cite.diplomatie._hasard(["naufrage", "port", int(a["k"])])
	var guerre := a_quai().filter(func(n): return _force_de(n) > 0.0)
	if guerre.size() < 2:                     # pas de quoi se battre : ils s'en prennent à une barque
		guerre = navires().filter(func(n): return fini(n) and type(n["t"])["genre"] == "peche")
	if guerre.size() < 2 or rng.randf() >= float(g["coule"]):
		return ""
	var perdu: Dictionary = guerre[rng.randi_range(0, guerre.size() - 1)]
	_sombrer(perdu)
	_perdre(perdu)
	return " " + str(g["coule_nous"]) % str(type(perdu["t"])["nom"])


## Le navire qui abordait nos marchands et s'est fait battre : nos canons ou nos soldats l'envoient par le fond.
func apres_l_assaut(x: Dictionary, gagne: bool) -> void:
	var v: Dictionary = flotte._pirate(x)
	if gagne and not v.is_empty():
		var leur := _selon(conf()["guerre"]["pirates"])
		couler(str(leur["t"]), leur.get("canons", false), v["p"], v["cap"], -1)


## L'un des nôtres coule là où il est ; à quai, il s'écarte d'abord du ponton.
func _sombrer(n: Dictionary) -> void:
	var v: Dictionary = flotte.ou("n:%d" % int(n["k"]))
	if v.is_empty():
		return
	var large := Vector2.ZERO
	var q := quai()
	if v.get("quai", false) and not q.is_empty():
		var cote: Vector2 = q["d"].orthogonal()
		large = q["d"] * 60.0 + cote * signf(cote.dot(v["p"] - q["a"]) + 0.01) * 80.0
		while large.length() > 1.0 and not navigable(cite.carte, v["p"] + large):
			large *= 0.7
	couler(str(n["t"]), n.get("canons", false), v["p"], v["cap"], 0, large)


## Un navire de plus au fond : on le voit sombrer (scripts/naufrage.gd) ; large : où il dérive d'abord.
func couler(t: String, arme: bool, p: Vector2, cap: float, blason: int, large := Vector2.ZERO) -> void:
	var e := etat()
	e["numero"] = int(e["numero"]) + 1
	e["epaves"] = epaves() + [{"k": e["numero"], "t": t, "canons": arme, "x": p.x, "y": p.y, "cap": cap, "b": blason,
		"dx": large.x, "dy": large.y, "a": Etat.temps_jeu}]


## Ceux qui sombrent en ce moment.
func epaves() -> Array:
	return etat().get("epaves", []).filter(func(e): return Etat.temps_jeu - float(e["a"]) < Naufrage.duree())


func _perdre(n: Dictionary) -> void:
	navires().erase(n)
	cite._memo.clear()
	change.emit()
