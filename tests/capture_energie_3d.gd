extends "res://tests/capture_energie.gd"
## La force à gérer, vue en 3D : la machine à vapeur, son arbre et ses courroies ; les pylônes, leurs fils, la ville la nuit,
## et une rue sans courant. « seul » : rien que ces images-là (vapeur, pres, tracer, lignes, nuit, noir, accus).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1600x900 -s tests/capture_energie_3d.gd -- dossier [graine] [seul,…]

const DEGAGE := 150.0      # unités sans arbre autour de ce qu'on photographie

var _seul: PackedStringArray = []
var _la: Node2D = null


func _initialize() -> void:
	super()
	_partie.forcer_3d = true
	var args := OS.get_cmdline_user_args()
	if args.size() > 2:
		_seul = args[2].split(",")


func veut(nom: String) -> bool:
	return _seul.is_empty() or nom in _seul


## Le personnage en p, l'œil tourné de lacet degrés, penché de plongée.
func vue(nom: String, p: Vector2, zoom: float, heure: float, lacet: float, plongee: float) -> void:
	_partie.monde.cite.regne.promenade = true
	if _partie.vue_haute:
		_partie.fermer_vue_haute()
	_partie.humain.position = p
	if _la == null:
		_la = Node2D.new()
		_partie.monde.add_child(_la)
	_la.position = p
	_partie.vue3d.regarde = _la
	_partie.monde.suivre(_partie.monde.point_vu(), true)
	_partie._cadrer()
	_partie._zoom_cible = zoom
	a_l_heure(heure)
	_partie.vue3d.lacet = deg_to_rad(lacet)
	_partie.vue3d.plongee = deg_to_rad(plongee)
	RenderingServer.render_loop_enabled = false
	for i in 60:                           # le morceau de carte se remplit d'abord
		await process_frame
	for o in _partie.monde.autour(p, DEGAGE):      # pas d'arbre devant l'objectif
		if _partie.monde.cite.naturel(o):
			_partie.monde.retirer_objet(o)
	var n := 0
	while n < 1500 and (n < 90 or not _partie.vue3d.complet()):
		await process_frame
		n += 1
	for m in _partie.vue3d._terrains:      # le décor suit sans attendre son tour
		_partie.vue3d._garnir(m)
	for i in 20:
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 12:
		await process_frame
	await prendre(nom)


func _jouer(graine: int) -> void:
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	RenderingServer.render_loop_enabled = false
	await images(3)
	await _partie.nouvelle_partie(graine)
	await images(5)
	var hud: Node = _partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	_partie.monde.placer_objet("feu_tribu", (_partie.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	for id in tech.etats:
		tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	var cite: Node = _partie.monde.cite
	await images(40)
	if not cite.existe():
		cite.fonder()
	_partie.camp._rayon_cite = 900.0
	Aide.tracer(cite, "usines", Aide.site(cite, "usines", Vector2(330, 130), [160, 600]))
	for l in cite.lots():
		_batir(cite, l, "batir_filature" if int(l["k"]) % 2 else "batir_atelier_machines")
	cite._apres_changement()
	await images(10)
	var rue: PackedVector2Array = cite.trait_de(etat.cite["quartiers"][0])
	_poser("batir_salle_machine", rue[0] - Vector2(110, 0))
	_poser("batir_salle_machine", rue[0] - Vector2(110, 60))
	etat.reserve["houille"] = 40
	etat.cite["population"] = 1500.0
	cite.regne.commencer()                 # tout de suite : sinon il commence pendant une image et rouvre la vue du ciel
	cite.regne.promenade = true
	hud.visible = false
	var m: Rect2 = cite.vapeur.sources()[0]["r"]
	if veut("accus"):                      # la salle d'accumulateurs et le champ solaire, de jour et de nuit
		_poser("batir_salle_accumulateurs", rue[0] - Vector2(260, 0))
		_poser("batir_champ_solaire", rue[0] - Vector2(260, 0))
		_poser("batir_laboratoire", rue[0] + Vector2(300, -60))      # à éclairer la nuit
		Aide.relier(cite, "ligne_electrique")
		cite.courant.compter(0.0)
		var x: Dictionary = cite.courant.sources().filter(func(y): return y["o"].def["id"] == "salle_accumulateurs")[0]
		cite.courant.etat()["charge"][x["cle"]] = 500.0
		var la_: Vector2 = Vector2(x["r"].position.x + 4, x["r"].end.y + 16)
		await vue("3d_8_accus", la_, 2.0, 0.45, 22, 22)
		cite.courant.compter(0.0)
		a_l_heure(0.9)
		cite.courant.compter(0.001)
		print("nuit : ", etat.cite["courant"])
		await vue("3d_9_accus_nuit", la_, 1.8, 0.9, 22, 24)
	if veut("tracer"):
		_partie.ouvrir_vue_haute()
		hud.visible = true
		_partie.deplacer_regard(rue[rue.size() / 2] - _partie.monde.regard, true)
		hud.vue_cite.choisir("arbre_transmission")
		await vue_haute()
		hud.vue_cite._brut = PackedVector2Array([cite.vapeur.bord(m, rue[0])]) + rue
		hud.vue_cite._gene = cite.batiments(cite.vapeur._cadre(rue).grow(200.0), 0, false)
		hud.vue_cite._route = cite.ligne("arbre_transmission").preparer(hud.vue_cite._brut, hud.vue_cite._gene)
		await images(6)
		await prendre("3d_1_tracer")
		hud.vue_cite.choisir("arbre_transmission")
		_partie.fermer_vue_haute()
		hud.visible = false
	Aide.relier(cite, "arbre_transmission")
	cite.vapeur.compter(0.01)
	print("vapeur : ", etat.cite.get("vapeur", {}))
	if veut("vapeur"):
		var i := rue.size() / 2
		var d := (rue[i - 4] - rue[i + 4]).normalized()
		await vue("3d_2_rue", rue[i], 2.6, 0.45, rad_to_deg(atan2(d.x, d.y)), 12)
		await vue("3d_2_arbre", rue[i], 0.9, 0.45, 8, 58)
	if veut("pres"):
		await vue("3d_3_machine", Vector2(m.get_center().x, m.end.y - 8), 2.2, 0.45, -24, 20)
	if not (veut("lignes") or veut("nuit") or veut("noir")):
		quit()
		return
	for t in [Vector2(420, 150), Vector2(420, 150)]:
		Aide.tracer(cite, "maisons", Aide.site(cite, "maisons", t, [120, 900]))
	for l in cite.lots():
		if l["t"] == "maisons":
			_batir(cite, l, "batir_immeuble")
	cite._apres_changement()
	_partie.camp._rayon_cite = 900.0
	await images(10)
	for r in ["batir_centrale_electrique", "batir_fonderie_aluminium", "batir_laboratoire"]:
		_poser(r)
	cite.courant.compter(0.01)
	Aide.relier(cite, "ligne_electrique")
	cite.courant.compter(0.01)
	print("courant : ", etat.cite.get("courant", {}))
	var q: PackedVector2Array = cite.trait_de(etat.cite["quartiers"][1])
	var la: Vector2 = q[q.size() / 2] + Vector2(0, 30)
	if veut("lignes"):
		await vue("3d_4_lignes", _partie.feu_tribu().position + Vector2(40, 0), 0.5, 0.45, 0, 50)
		await vue("3d_5_pylone", cite.courant.sources()[0]["r"].get_center() + Vector2(20, 60), 1.3, 0.45, -16, 20)
	if veut("nuit"):
		await vue("3d_6_nuit", la, 0.8, 0.9, 14, 38)
	if veut("noir"):
		cite.courant.regler("rues", 2)
		await vue("3d_7_rue_coupee", la, 0.8, 0.9, 14, 38)
	quit()


func vue_haute() -> void:
	RenderingServer.render_loop_enabled = false
	var n := 0
	while n < 1200 and (n < 90 or not _partie.vue3d.complet()):
		await process_frame
		n += 1
	RenderingServer.render_loop_enabled = true
