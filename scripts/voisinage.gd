extends Node
## Chercher les parties ouvertes sur le même wifi, depuis un navigateur (demande d'Axel du 21/12).
## Un navigateur ne peut pas fouiller le wifi. Mais les appareils d'une même box sortent sur
## internet par la même adresse : un serveur STUN la dit à chacun, et son empreinte (jamais
## l'adresse elle-même) donne un nom de rendez-vous commun sur le service de mise en relation.
## Des inconnus peuvent partager cette adresse (certains opérateurs) : l'hôte accepte chacun.

signal trouve                           # la liste des parties a changé
signal fini(raison: String)             # recherche terminée ("" : elle a pu se faire)
signal demande(src: String, nom: String)   # hôte : quelqu'un d'à côté veut entrer
signal reponse(code: String)            # invité : le code de la partie, ou "" si l'hôte refuse

const Liaison := preload("res://scripts/liaison.gd")
const Relais := preload("res://scripts/relais.gd")

var parties: Array = []                 # [{src, nom, joueurs}]
var presenter: Callable                 # hôte : renvoie {nom, joueurs}
var _relais: RefCounted = null
var _hote := false
var _place := 1
var _salle := ""
var _pc: WebRTCPeerConnection = null
var _canal: WebRTCDataChannel = null
var _attente := -1.0
var _jeton := ""


func _conf() -> Dictionary:
	return Donnees.ensemble.get("voisinage", {})


func _nom(place: int) -> String:
	return "%swifi-%s-%d" % [Donnees.ensemble.get("mise_en_relation", {}).get("prefixe", ""), _salle, place]


## Hôte : se rendre visible de ses voisins de wifi. Sans effet si l'adresse reste inconnue.
func annoncer() -> void:
	_hote = true
	_demander_adresse()


func chercher() -> void:
	_hote = false
	parties = []
	_demander_adresse()


func fermer() -> void:
	if _relais != null:
		_relais.raccrocher()
	_relais = null
	_pc = null
	_attente = -1.0


func _demander_adresse() -> void:
	fermer()
	_attente = float(_conf().get("delai_adresse_s", 8.0))
	_pc = WebRTCPeerConnection.new()
	_pc.initialize({"iceServers": [{"urls": Donnees.ensemble.get("annonceurs", [])}]})
	_canal = _pc.create_data_channel("adresse")      # gardé : sans canal, le navigateur ne cherche pas d'adresse
	var pc := _pc
	pc.session_description_created.connect(func(t: String, sdp: String): pc.set_local_description(t, sdp))
	pc.ice_candidate_created.connect(func(_m: String, _i: int, c: String): _sur_adresse(adresse_de(c)))
	pc.create_offer()


## L'adresse publique lue dans une candidature ICE « srflx » (IPv4 seulement : en IPv6 chaque
## appareil a la sienne) ; vide si ce n'en est pas une.
static func adresse_de(candidat: String) -> String:
	var mots := candidat.split(" ", false)
	var typ := mots.find("typ")
	if typ < 5 or typ + 1 >= mots.size() or mots[typ + 1] != "srflx":
		return ""
	return mots[4] if mots[4].is_valid_ip_address() and not (":" in mots[4]) else ""


func _sur_adresse(ip: String) -> void:
	if ip == "" or _relais != null or _pc == null:
		return
	_pc = null
	_salle = ("aube|" + ip).sha256_text().left(16)
	_place = 1
	_jeton = Liaison.tirer(10)
	_attente = float(_conf().get("delai_recherche_s", 5.0)) if not _hote else -1.0
	_relais = Relais.new()
	_relais.ouvert.connect(_sur_ouvert)
	_relais.message.connect(_sur_message)
	_relais.coupe.connect(_sur_coupe)
	_relais.appeler(_nom(1) if _hote else str(Donnees.ensemble.get("mise_en_relation", {}).get("prefixe", "")) + Liaison.tirer(12), _jeton)


func _places() -> int:
	return int(_conf().get("parties_max", 3))


func _sur_ouvert() -> void:
	if not _hote:
		for p in range(1, _places() + 1):
			_relais.dire("OFFER", _nom(p), {"t": "qui"})


func _sur_coupe(nom_pris: bool) -> void:
	if not _hote:
		if _attente >= 0.0:
			_attente = -1.0
			fini.emit("service")
		return
	# la place est prise par une autre partie du même wifi : la suivante
	if nom_pris:
		_place += 1
	if _place <= _places():
		await get_tree().create_timer(float(Donnees.ensemble.get("mise_en_relation", {}).get("reprise_s", 4.0)), true, false, true).timeout
		if _relais != null and not _relais.pret:
			_relais.appeler(_nom(_place), _jeton)


func _sur_message(m: Dictionary) -> void:
	var c = m.get("payload")
	var src := str(m.get("src", ""))
	if str(m.get("type", "")) != "OFFER" or not (c is Dictionary) or src == "":
		return
	match str(c.get("t", "")):
		"qui":
			if _hote:
				var p: Dictionary = presenter.call()
				_relais.dire("OFFER", src, {"t": "partie", "nom": p["nom"], "joueurs": p["joueurs"]})
		"partie":
			if not _hote and parties.size() < _places() and not parties.any(func(x): return x["src"] == src):
				parties.append({"src": src, "nom": str(c.get("nom", "")).left(24), "joueurs": int(c.get("joueurs", 1))})
				trouve.emit()
		"demande":
			if _hote:
				demande.emit(src, str(c.get("nom", "")).left(24))
		"viens":
			if not _hote and parties.any(func(x): return x["src"] == src):
				reponse.emit(str(c.get("code", "")).left(16))


func demander(src: String, nom: String) -> void:
	_relais.dire("OFFER", src, {"t": "demande", "nom": nom})


## code vide : l'hôte refuse.
func repondre(src: String, code: String) -> void:
	if _relais != null:
		_relais.dire("OFFER", src, {"t": "viens", "code": code})


func _process(delta: float) -> void:
	if _pc != null:
		_pc.poll()
	if _relais != null:
		_relais.suivre(delta / maxf(0.01, Engine.time_scale))
	if _attente >= 0.0:
		_attente -= delta / maxf(0.01, Engine.time_scale)
		if _attente < 0.0:
			_attente = -1.0
			# (la ligne reste ouverte pour demander à entrer)
			if not _hote:
				fini.emit("" if _relais != null and _relais.pret else ("voisinage" if _relais == null else "service"))
			_pc = null
