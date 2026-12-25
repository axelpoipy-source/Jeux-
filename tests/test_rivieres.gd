extends SceneTree
## Les rivières se rejoignent et finissent toutes dans la mer (Axel, 24/12) : scripts/rivieres.gd.
## Lancer : godot --headless --path . -s tests/test_rivieres.gd
var echecs := 0
var Gen: GDScript
const COTE := 700            # cases d'un bord à l'autre du pays regardé


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok    " if ok else "  ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _initialize() -> void:
	await process_frame
	var etat: Node = root.get_node("Etat")
	Gen = load("res://scripts/generateur_carte.gd")
	etat.version_monde = etat.VERSION_MONDE
	for g in [2, 5]:
		_jusqu_a_la_mer(g)
	_confluents(5)
	_coutures()
	etat.version_monde = 4
	verifier(Gen.new(5).reseau == null, "un monde commencé avant garde ses rivières")
	etat.version_monde = etat.VERSION_MONDE
	print("test_rivieres : ", "OK" if echecs == 0 else "%d ÉCHEC(S)" % echecs)
	quit(1 if echecs else 0)


## Chaque nappe d'eau courante du pays touche la mer, ou sort du pays regardé.
func _jusqu_a_la_mer(g: int) -> void:
	var gen = Gen.new(g)
	var n := COTE
	var e := PackedByteArray()
	e.resize(n * n)
	var courante := 0
	var fleuve := 0
	var terre := 0
	for y in n:
		for x in n:
			var eau: String = gen.sommet_brut(x - n / 2, y - n / 2)[2]
			e[y * n + x] = {"mer": 2, "riviere": 1, "fleuve": 1}.get(eau, 0)
			courante += int(eau in ["riviere", "fleuve"])
			fleuve += int(eau == "fleuve")
			terre += int(eau == "")
	var vu := PackedByteArray()
	vu.resize(n * n)
	var perdues: Array = []
	var nappes := 0
	for k0 in n * n:
		if k0 % n in [0, n - 1] or k0 / n in [0, n - 1] or vu[k0] or e[k0] != 1:
			continue
		var f := PackedInt32Array([k0])
		vu[k0] = 1
		var i := 0
		var arrivee := false
		while i < f.size():
			var k := f[i]
			i += 1
			var x := k % n
			var y := k / n
			if x == 0 or y == 0 or x == n - 1 or y == n - 1:
				arrivee = true
				continue
			for d in [1, -1, n, -n, n + 1, n - 1, 1 - n, -n - 1]:
				if e[k + d] == 2:
					arrivee = true
				elif e[k + d] == 1 and not vu[k + d]:
					vu[k + d] = 1
					f.append(k + d)
		nappes += 1
		if not arrivee:
			perdues.append(Vector2i(k0 % n - n / 2, k0 / n - n / 2))
	verifier(perdues.is_empty(), "monde %d : les %d rivières vont à la mer %s" % [g, nappes, perdues])
	verifier(courante > terre * 0.03 and courante < terre * 0.15, "monde %d : assez d'eau courante, sans noyer le pays (%.1f %%)" % [g, 100.0 * courante / terre])
	verifier(fleuve > 0 and fleuve < courante * 0.5, "monde %d : des fleuves, et surtout des rivières à gué" % g)


## Une rivière grossit de ce qu'elle reçoit, et plusieurs se rejoignent.
func _confluents(g: int) -> void:
	var r = Gen.new(g).reseau
	r.lire(0.0, 0.0)
	var bouts := {}
	for traits in r._pans.values():
		for liste in traits.values():
			for t in liste:
				var cle := Vector2i(roundi(t[2]), roundi(t[3]))
				bouts[cle] = bouts.get(cle, {})
				bouts[cle][Vector2i(roundi(t[0]), roundi(t[1]))] = true
				if t[5] < t[4] - 0.001:
					verifier(false, "une rivière maigrit en descendant")
					return
	var confluents := bouts.values().filter(func(b): return b.size() > 1).size()
	verifier(confluents >= 10, "des rivières se rejoignent (%d confluents)" % confluents)


## D'un pan à l'autre du réseau, la même rivière.
func _coutures() -> void:
	var pires := 0.0
	for g in 4:
		var r = Gen.new(g + 1).reseau
		var large: float = r.ecart * float(r.c["pan"])
		r._calculer(Vector2i(0, 0))
		r._calculer(Vector2i(-1, 0))
		r._calculer(Vector2i(0, -1))
		for k in 2000:
			var s := k / 2000.0
			for v in [[Vector2i(-1, 0), Vector2(0.0, s * large * r.HAUT)], [Vector2i(0, -1), Vector2(s * large, 0.0)]]:
				var a: Vector2 = r._lire_dans(Vector2i.ZERO, v[1])
				var b: Vector2 = r._lire_dans(v[0], v[1])
				if maxf(a.x, b.x) > -2.0:
					pires = maxf(pires, absf(a.x - b.x))
	verifier(pires < 0.01, "les pans du réseau se raccordent (écart %.3f case)" % pires)
