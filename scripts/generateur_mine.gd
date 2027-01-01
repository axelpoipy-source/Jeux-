class_name GenerateurMine
extends GenerateurGrotte
## L'intérieur d'une mine de montagne (data/gisements.json « galerie ») : une galerie étayée qui suit le filon,
## tronçon après tronçon. Seuls les « creuse » premiers sont ouverts ; quand le filon mis au jour au bout du dernier
## est vidé, le suivant se perce à sa place (scripts/gisements.gd). Chaque tronçon a son propre tirage : ce qui est
## déjà creusé ne bouge jamais quand la mine avance.

var sorte := ""
var creuse := 1


func _init(graine: int, c: String, morceau: Vector2i, cu: float, nm: int, s: String, n_creuse: int) -> void:
	super(graine, c, morceau, "", cu, nm, true, "")
	sorte = s
	creuse = clampi(n_creuse, 1, troncons(s))
	_etapes = [_percer.bind(graine), _nettoyer, _nettoyer, _fermer_le_seuil, _garnir]


## Jusqu'où va une mine de cette sorte.
static func troncons(s: String) -> int:
	return int(Donnees.gisements["sortes"][s].get("troncons", 1))


var _poses: Array = []            # ce qui se trouve dans la mine : [identifiant, place en cases, clé]


func _percer(graine: int) -> void:
	var g: Dictionary = Donnees.gisements["galerie"]
	var so: Dictionary = Donnees.gisements["sortes"][sorte]
	var r := float(g["rayon"])
	var ch := Vector2(float(g["chambre"][0]), float(g["chambre"][1]))
	var nic: Dictionary = g["niche"]
	var e: Dictionary = conf.get("entree", {})
	var bas := Vector2(roundf(l * 0.5), h - 6.0)
	var tete := bas - Vector2(0, 4)
	_tunnel(bas, tete, r)
	sortie = (Vector2(origine) + bas + Vector2(0, r - 1.0)) * case_u
	arrivee = sortie - Vector2(0, float(e.get("arrivee_px", 44)))
	_poses.append([str(g["etai"]), tete + Vector2(0, 1.5), "s:%s:seuil" % cle])
	for k in creuse:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([graine, "mine", cle, k])
		var lon := rng.randf_range(float(g["longueur"][0]), float(g["longueur"][1]))
		var x := clampf(tete.x + rng.randf_range(float(g["ecart"][0]), float(g["ecart"][1])), 14.0, l - 14.0)
		var c := Vector2(x, tete.y - lon)
		_tunnel(tete, c, r)
		_creuser(c, ch)
		salles.append({"c": c, "r": ch, "role": "chambre", "profondeur": float(k)})
		# les cadres de bois, en travers de la galerie
		var pas := float(g["etai_cases"])
		for q in range(1, int((lon - ch.y) / pas) + 1):
			var t := q * pas / lon
			_poses.append([str(g["etai"]), tete.lerp(c, t), "s:%s:%d:e%d" % [cle, k, q]])
		# le filon, au fond de la chambre ; derrière lui, le tronçon suivant
		var front := _au_fond(c)
		_poses.append([str(so["front"]), front + Vector2(0, 0.6), "s:%s:%d:front" % [cle, k]])
		_poses.append([str(g["deblais"]), c + Vector2((-1.0 if rng.randf() < 0.5 else 1.0) * (ch.x - 1.2), 0.6), "s:%s:%d:tas" % [cle, k]])
		_poses.append([str(g["lampe"]), c + Vector2((-1.0 if rng.randf() < 0.5 else 1.0) * (ch.x - 0.8), -0.8), "s:%s:%d:lampe" % [cle, k]])
		if k > 0 and rng.randf() < float(nic["part"]):
			var cote := -1.0 if rng.randf() < 0.5 else 1.0
			var depuis := tete.lerp(c, 0.42)
			var n2 := depuis + Vector2(cote * float(nic["ecart"]), 0)
			_tunnel(depuis, n2, r * 0.85)
			_creuser(n2, Vector2(float(nic["rayon"][0]), float(nic["rayon"][1])))
			_poses.append([str(so["front"]), _au_fond(n2) + Vector2(0, 0.6), "s:%s:%d:niche" % [cle, k]])
		for q in rng.randi_range(1, 3):
			_poses.append([str(so["eclat"]), c + Vector2(rng.randf_range(-0.6, 0.6) * ch.x, rng.randf_range(0.0, 0.55) * ch.y), "s:%s:%d:m%d" % [cle, k, q]])
		tete = front


## Un tunnel de p à q, plus haut que large : la paroi du nord mange une case et demie de sol.
func _tunnel(p: Vector2, q: Vector2, r: float) -> void:
	var pas := maxi(1, ceili(p.distance_to(q) * 2.0))
	for i in pas + 1:
		var c := p.lerp(q, float(i) / pas)
		_passage.append(c)
		_creuser(c, Vector2(r, r + 0.7 if absf(q.x - p.x) > absf(q.y - p.y) else r))


## Le pied de la paroi du nord, droit devant c : c'est là que le filon se montre. (La paroi descend d'une case et
## demie sur le sol.)
func _au_fond(c: Vector2) -> Vector2:
	var y := roundi(c.y)
	while a(roundi(c.x), y - 1) == SOL:
		y -= 1
	return Vector2(roundf(c.x), y + 0.5 + float(conf.get("paroi_hauteur_px", 26)) / case_u - 1.0)


func _garnir() -> void:
	_ajouter(str(conf.get("entree", {}).get("objet_sortie", "sortie_grotte")), sortie + Vector2(0, float(conf.get("entree", {}).get("sortie_dy_px", 6))))
	for p in _poses:
		objets.append({"id": p[0], "pos": _monde(p[1]).round(), "cle": p[2], "biome": str(conf.get("biome", "grotte"))})
