extends Node
## Relie les appareils des joueurs et transporte leurs messages, sans rien savoir du jeu.
## Deux transports :
##  - « web » : WebRTC de navigateur à navigateur. Un service de mise en relation (protocole PeerJS,
##    data/ensemble.json) présente les joueurs l'un à l'autre, puis tout passe en direct ;
##  - « directe » : WebSocket vers l'adresse de l'hôte (tests, et plus tard versions installées).
## L'hôte porte toujours le numéro 1.

signal prete(code: String)              # l'hôte peut être rejoint avec ce code
signal arrive(id: int)                  # un appareil est relié
signal parti(id: int)
signal recu(id: int, message: Dictionary)
signal echec(raison: String)            # clé de data/ensemble.json « messages »

const Relais := preload("res://scripts/relais.gd")
const ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"      # sans I, L, O, 0, 1 : on peut le dicter
const MORCEAU := 12000                  # octets : un grand message voyage en morceaux
const TAILLE_MAX := 8 << 20
const PORT := 24650

var directe := false
var hote := false
var code := ""
var pair: MultiplayerPeer = null
var _relais: RefCounted = null          # la ligne vers le service de mise en relation
var _joint := false                     # le service a déjà répondu
var _jeton := ""
var _moi := ""
var _reprise := 0.0
var _vers: Dictionary = {}              # numéro -> nom de l'appareil sur le service
var _connexions: Dictionary = {}        # numéro -> [WebRTCPeerConnection, temps d'attente]
var _relies: Dictionary = {}
var _recomposer: Dictionary = {}        # numéro -> [morceaux reçus]
var _repris := false                    # hôte : partie rouverte sous un code déjà donné
var _refus := 0                         # combien de fois ce code était encore pris
var _attente := -1.0                    # invité : temps passé à chercher l'hôte


func _conf() -> Dictionary:
	return Donnees.ensemble.get("mise_en_relation", {})


func _delai() -> float:
	return float(Donnees.ensemble.get("delai_liaison_s", 30.0))


## Nom tiré au sort par le système (jamais la graine du monde : il ne change rien au jeu et ne doit
## pas se deviner).
static func tirer(n: int) -> String:
	var s := ""
	for o in Crypto.new().generate_random_bytes(n):
		s += ALPHABET[o % ALPHABET.length()]
	return s


## code_voulu : rouvrir une partie sous le même code (le lien déjà envoyé marche encore).
func ouvrir(code_voulu := "") -> void:
	hote = true
	_repris = code_voulu != ""
	_refus = 0
	if directe:
		var p := WebSocketMultiplayerPeer.new()
		if p.create_server(PORT) != OK:
			echec.emit("service")
			return
		_adopter(p)
		code = "127.0.0.1"
		prete.emit(code)
		return
	code = code_voulu if _repris else tirer(8)
	_moi = str(_conf().get("prefixe", "")) + code
	var r := WebRTCMultiplayerPeer.new()
	r.create_server()
	_adopter(r)
	_appeler_service()


func rejoindre(c: String) -> void:
	hote = false
	code = c
	_attente = 0.0
	if directe:
		var p := WebSocketMultiplayerPeer.new()
		if p.create_client("ws://%s:%d" % [c, PORT]) != OK:
			echec.emit("liaison")
			return
		_adopter(p)
		return
	_moi = str(_conf().get("prefixe", "")) + tirer(12)
	_appeler_service()


func fermer() -> void:
	if pair != null:
		pair.close()
	pair = null
	if _relais != null:
		_relais.raccrocher()
	_relais = null
	_connexions.clear()
	_relies.clear()
	set_process(false)


func _adopter(p: MultiplayerPeer) -> void:
	pair = p
	if directe:
		p.inbound_buffer_size = 1 << 20
		p.outbound_buffer_size = 1 << 20
	p.peer_connected.connect(_sur_relie)
	p.peer_disconnected.connect(_sur_parti)


func _sur_relie(id: int) -> void:
	if _relies.has(id):
		return
	_relies[id] = true
	_attente = -1.0
	arrive.emit(id)


func _sur_parti(id: int) -> void:
	_connexions.erase(id)
	_vers.erase(id)
	_recomposer.erase(id)
	if _relies.erase(id):
		parti.emit(id)


func relies() -> Array:
	return _relies.keys()


# ------------------------------------------------------------------ messages
func envoyer(id: int, message: Dictionary, fiable := true) -> void:
	if pair == null or not _relies.has(id):
		return
	var o := var_to_bytes(message)
	if fiable:
		var brut := o.size()
		o = o.compress(FileAccess.COMPRESSION_DEFLATE)
		var total := maxi(1, ceili(o.size() / float(MORCEAU)))
		for i in total:
			_poster(id, var_to_bytes([i, total, brut, o.slice(i * MORCEAU, (i + 1) * MORCEAU)]), true)
	else:
		_poster(id, var_to_bytes(message), false)


func _poster(id: int, o: PackedByteArray, fiable: bool) -> void:
	pair.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if fiable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	pair.set_target_peer(id)
	pair.put_packet(o)


func couper(id: int) -> void:
	if pair != null and _relies.has(id):
		pair.disconnect_peer(id)
		_sur_parti(id)


## Un paquet vient d'un autre appareil : rien n'est supposé de sa forme.
func _lire(id: int, o: PackedByteArray) -> void:
	var v = bytes_to_var(o)
	if v is Dictionary:
		recu.emit(id, v)
		return
	if not (v is Array) or v.size() != 4 or not (v[0] is int and v[1] is int and v[2] is int and v[3] is PackedByteArray):
		return
	if v[1] < 1 or v[1] * MORCEAU > TAILLE_MAX or v[2] < 1 or v[2] > TAILLE_MAX:
		return
	if v[0] == 0:
		_recomposer[id] = PackedByteArray()
	if not _recomposer.has(id):
		return
	_recomposer[id].append_array(v[3])
	if _recomposer[id].size() > TAILLE_MAX:
		_recomposer.erase(id)
	elif v[0] == v[1] - 1:
		var clair: PackedByteArray = _recomposer[id].decompress(v[2], FileAccess.COMPRESSION_DEFLATE)
		_recomposer.erase(id)
		var m = bytes_to_var(clair) if not clair.is_empty() else null
		if m is Dictionary:
			recu.emit(id, m)


func _process(delta: float) -> void:
	# le temps du jeu accéléré ou en pause ne change rien aux délais du réseau
	var d := delta / maxf(0.01, Engine.time_scale)
	if _attente >= 0.0:
		_attente += d
		if _attente > _delai():
			_attente = -1.0
			echec.emit("liaison" if directe or _joint or not _connexions.is_empty() else "service")
			return
	_suivre_service(d)
	if pair == null:
		return
	pair.poll()
	while pair != null and pair.get_available_packet_count() > 0:
		var id := pair.get_packet_peer()
		_lire(id, pair.get_packet())
	for id in _connexions.keys():
		if _relies.has(id):
			continue
		_connexions[id][1] += d
		if _connexions[id][1] > _delai() or _connexions[id][0].get_connection_state() == WebRTCPeerConnection.STATE_FAILED:
			_connexions.erase(id)
			if pair != null and pair.has_peer(id):
				pair.remove_peer(id)
			if not hote:
				_attente = -1.0
				echec.emit("liaison")
				return


# ------------------------------------------------------------------ mise en relation (web)
func _appeler_service() -> void:
	if _jeton == "":
		_jeton = tirer(10)
	if _relais == null:
		_relais = Relais.new()
		_relais.ouvert.connect(_sur_ouvert)
		_relais.message.connect(_sur_service)
		_relais.coupe.connect(_sur_coupe)
	_relais.appeler(_moi, _jeton)


func _dire(type: String, dst: String, contenu: Dictionary) -> void:
	if _relais != null:
		_relais.dire(type, dst, contenu)


func _suivre_service(d: float) -> void:
	if _reprise > 0.0:
		_reprise -= d
		if _reprise <= 0.0:
			_appeler_service()
	if _relais != null:
		_relais.suivre(d)


func _sur_ouvert() -> void:
	_joint = true
	if hote:
		_attente = -1.0
		prete.emit(code)
	else:
		_dire("OFFER", str(_conf().get("prefixe", "")) + code, {"t": "bonjour"})


func _sur_coupe(nom_pris: bool) -> void:
	if nom_pris and _repris and not _joint:
		# juste après un rechargement, le service garde le nom quelques secondes ; au-delà, la partie
		# est encore ouverte dans un autre onglet
		_refus += 1
		if _refus >= int(_conf().get("essais_reprise", 3)):
			echec.emit("deja_ouverte")
			return
	if hote or _connexions.is_empty():
		# l'hôte reste joignable : le service est rappelé sous le même nom
		_reprise = float(_conf().get("reprise_s", 4.0))
		if hote and not _joint:
			_attente = maxf(_attente, 0.0)


func _sur_service(m: Dictionary) -> void:
	var c = m.get("payload")
	var src := str(m.get("src", ""))
	match str(m.get("type", "")):
		"EXPIRE":
			# le service n'a pas trouvé l'hôte
			if not hote and _connexions.is_empty():
				_attente = -1.0
				echec.emit("introuvable")
		"OFFER":
			if not (c is Dictionary):
				return
			if hote and c.get("t") == "bonjour":
				_accueillir(src)
			elif not hote and pair == null and c.get("t") == "complet":
				_attente = -1.0
				echec.emit("complet")
			elif not hote and pair == null and c.get("t") == "offer" and int(c.get("id", 0)) > 1:
				var r := WebRTCMultiplayerPeer.new()
				r.create_client(int(c["id"]))
				_adopter(r)
				_connecter(1, src)
				_connexions[1][0].set_remote_description("offer", str(c.get("sdp", "")))
		"ANSWER":
			var id := _numero(src)
			if hote and id > 0 and c is Dictionary:
				_connexions[id][0].set_remote_description("answer", str(c.get("sdp", "")))
		"CANDIDATE":
			var id := _numero(src)
			if id > 0 and c is Dictionary:
				_connexions[id][0].add_ice_candidate(str(c.get("m", "")), int(c.get("i", 0)), str(c.get("n", "")))


func _numero(nom: String) -> int:
	for id in _vers:
		if _vers[id] == nom and _connexions.has(id):
			return id
	return 0


func _accueillir(src: String) -> void:
	if _numero(src) > 0:
		return
	if _connexions.size() + 1 >= int(Donnees.ensemble.get("joueurs_max", 4)):
		_dire("OFFER", src, {"t": "complet"})
		return
	var id := 2
	while _connexions.has(id) or _relies.has(id):
		id += 1
	_connecter(id, src)
	_connexions[id][0].create_offer()


func _connecter(id: int, nom: String) -> void:
	var pc := WebRTCPeerConnection.new()
	var annonceurs: Array = Donnees.ensemble.get("annonceurs", [])
	pc.initialize({"iceServers": [{"urls": annonceurs}] if not annonceurs.is_empty() else []})
	pc.session_description_created.connect(func(type: String, sdp: String):
		pc.set_local_description(type, sdp)
		_dire("OFFER" if type == "offer" else "ANSWER", nom, {"t": type, "sdp": sdp, "id": id}))
	pc.ice_candidate_created.connect(func(m: String, i: int, n: String):
		_dire("CANDIDATE", nom, {"m": m, "i": i, "n": n}))
	_vers[id] = nom
	_connexions[id] = [pc, 0.0]
	pair.add_peer(pc, id)
