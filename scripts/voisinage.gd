extends Node
## Chercher les parties ouvertes sur le même wifi, depuis un navigateur (demande d'Axel du 21/12).
## Un navigateur ne peut pas fouiller le wifi. Mais les appareils d'une même box sortent sur
## internet par la même adresse : un serveur STUN la dit à chacun, et son empreinte (jamais
## l'adresse elle-même) donne un nom de rendez-vous commun sur les messageries publiques
## (messager.gd). PeerJS ne sert pas ici : il n'accepte que la mise en relation de deux navigateurs.
## Des inconnus peuvent partager cette adresse (certains opérateurs) : l'hôte accepte chacun.

signal trouve                           # la liste des parties a changé
signal fini(raison: String)             # recherche terminée ("" : elle a pu se faire)
signal demande(src: String, nom: String)   # hôte : quelqu'un d'à côté veut entrer
signal reponse(code: String)            # invité : le code de la partie, ou "" si l'hôte refuse

const Liaison := preload("res://scripts/liaison.gd")
const Messager := preload("res://scripts/messager.gd")
const TOURS := 100000                   # l'empreinte coûte cher à refaire : on ne retrouve pas l'adresse en les essayant toutes

var parties: Array = []                 # [{src, nom, joueurs}]
var presenter: Callable                 # hôte : renvoie {nom, joueurs}
var _lignes: Array = []                 # une ligne par messagerie
var _hote := false
var _moi := ""
var _salle := ""
var _entendus: Dictionary = {}          # le même message arrive par chaque messagerie
var _pc: WebRTCPeerConnection = null
var _canal: WebRTCDataChannel = null
var _attente := -1.0


func _conf() -> Dictionary:
	return Donnees.ensemble.get("voisinage", {})


## Hôte : se rendre visible de ses voisins de wifi. Sans effet si l'adresse reste inconnue.
func annoncer() -> void:
	_hote = true
	_demander_adresse()


func chercher() -> void:
	_hote = false
	parties = []
	_demander_adresse()


func fermer() -> void:
	for l in _lignes:
		l.raccrocher()
	_lignes.clear()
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


static func salle_de(ip: String) -> String:
	var o := ("aube|" + ip).sha256_buffer()
	var h := HashingContext.new()
	for i in TOURS:
		h.start(HashingContext.HASH_SHA256)
		h.update(o)
		o = h.finish()
	return o.hex_encode().left(32)


func _sur_adresse(ip: String) -> void:
	if ip == "" or not _lignes.is_empty() or _pc == null:
		return
	_pc = null
	_salle = salle_de(ip)
	_moi = Liaison.tirer(12)
	_entendus.clear()
	_attente = float(_conf().get("delai_recherche_s", 5.0)) if not _hote else -1.0
	for adresse in Donnees.ensemble.get("messagers", []):
		var l := Messager.new(str(adresse), _salle)
		_lignes.append(l)
		var i := _lignes.size() - 1
		l.ouvert.connect(func(): _sur_ouvert(_lignes[i]))
		l.message.connect(_sur_message)
		l.coupe.connect(func(_pris): _rappeler(i))
		# l'hôte écoute au rendez-vous commun, celui qui cherche sous un nom à lui
		l.appeler(_salle if _hote else _moi, "")


func _rappeler(i: int) -> void:
	await get_tree().create_timer(float(Donnees.ensemble.get("mise_en_relation", {}).get("reprise_s", 4.0)), true, false, true).timeout
	if i < _lignes.size() and not _lignes[i].pret:
		_lignes[i].appeler(_salle if _hote else _moi, "")


func _dire(dst: String, contenu: Dictionary) -> void:
	contenu["de"] = _moi
	contenu["k"] = Liaison.tirer(8)
	for l in _lignes:
		l.dire("VOISIN", dst, contenu)


func _sur_ouvert(ligne: RefCounted) -> void:
	if not _hote:
		ligne.dire("VOISIN", _salle, {"t": "qui", "de": _moi, "k": Liaison.tirer(8)})


func _sur_message(m: Dictionary) -> void:
	var c = m.get("payload")
	if not (c is Dictionary) or _entendus.has(c.get("k")):
		return
	if _entendus.size() > 200:
		_entendus.clear()
	_entendus[c.get("k")] = true
	var src := str(c.get("de", "")).left(16)
	match str(c.get("t", "")):
		"qui":
			if _hote:
				var p: Dictionary = presenter.call()
				_dire(src, {"t": "partie", "nom": p["nom"], "joueurs": p["joueurs"]})
		"partie":
			if not _hote and parties.size() < int(_conf().get("parties_max", 3)) and not parties.any(func(x): return x["src"] == src):
				parties.append({"src": src, "nom": str(c.get("nom", "")).left(24), "joueurs": int(c.get("joueurs", 1))})
				trouve.emit()
		"demande":
			if _hote and c.get("pour") == _moi:
				demande.emit(src, str(c.get("nom", "")).left(24))
		"viens":
			if not _hote and parties.any(func(x): return x["src"] == src):
				reponse.emit(str(c.get("code", "")).left(16))


func demander(src: String, nom: String) -> void:
	_dire(_salle, {"t": "demande", "nom": nom, "pour": src})


## code vide : l'hôte refuse.
func repondre(src: String, code: String) -> void:
	_dire(src, {"t": "viens", "code": code})


func _process(delta: float) -> void:
	if _pc != null:
		_pc.poll()
	for l in _lignes.duplicate():
		l.suivre(delta / maxf(0.01, Engine.time_scale))
	if _attente >= 0.0:
		_attente -= delta / maxf(0.01, Engine.time_scale)
		if _attente < 0.0:
			_attente = -1.0
			# (la ligne reste ouverte pour demander à entrer)
			if not _hote:
				fini.emit("" if _lignes.any(func(l): return l.pret) else "voisinage")
			_pc = null
