extends Node
## Relie les appareils des joueurs et transporte leurs messages, sans rien savoir du jeu.
## Deux transports :
##  - « web » : WebRTC de navigateur à navigateur. Des services gratuits de mise en relation (PeerJS,
##    relais.gd, et des messageries publiques, messager.gd ; data/ensemble.json) présentent les joueurs
##    l'un à l'autre : on parle par tous à la fois, il suffit qu'un seul réponde. Puis tout passe en direct ;
##  - « directe » : WebSocket vers l'adresse de l'hôte (tests, et plus tard versions installées).
## L'hôte porte toujours le numéro 1.

signal prete(code: String)              # l'hôte peut être rejoint avec ce code
signal arrive(id: int)                  # un appareil est relié
signal parti(id: int)
signal recu(id: int, message: Dictionary)
signal attend(raison: String)           # invité : ce qui retient l'arrivée ; on réessaie tout seul
signal echec(raison: String)            # on renonce (les deux : clé de data/ensemble.json « messages »)

const Relais := preload("res://scripts/relais.gd")
const Messager := preload("res://scripts/messager.gd")
const ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"      # sans I, L, O, 0, 1 : on peut le dicter
const MORCEAU := 12000                  # octets : un grand message voyage en morceaux
const TAILLE_MAX := 8 << 20
const PORT := 24650

var directe := false
var hote := false
var code := ""
var pair: MultiplayerPeer = null
var _lignes: Array = []                 # [[ligne vers un service, temps avant de la rappeler]]
var _depuis := 0.0                      # hôte : heure d'ouverture ; à deux onglets, le dernier garde la partie
var _jeton := ""
var _pris := 0                          # hôte : combien de fois de suite le service tenait déjà ce nom
var _moi := ""
var _vers: Dictionary = {}              # numéro -> nom de l'appareil sur le service
var _connexions: Dictionary = {}        # numéro -> {pc, attente, lien, dit : [messages déjà envoyés], repondu}
var _relies: Dictionary = {}
var _recomposer: Dictionary = {}        # numéro -> [morceaux reçus]
var _relance := -1.0                    # invité : temps avant de rappeler l'hôte
var _sans_reponse := 0                  # invité : appels restés sans aucune réponse
var _sans_service := 0.0                # invité : temps passé sans joindre le service


func _conf() -> Dictionary:
	return Donnees.ensemble.get("mise_en_relation", {})


func _delai() -> float:
	return float(Donnees.ensemble.get("delai_liaison_s", 20.0))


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
	if directe:
		var p := WebSocketMultiplayerPeer.new()
		if p.create_server(PORT) != OK:
			echec.emit("service")
			return
		_adopter(p)
		code = "127.0.0.1"
		prete.emit(code)
		return
	code = code_voulu if code_voulu != "" else tirer(8)
	_depuis = Time.get_unix_time_from_system()
	_moi = str(_conf().get("prefixe", "")) + code
	var r := WebRTCMultiplayerPeer.new()
	r.create_server()
	_adopter(r)
	_appeler_service()


## L'invité appelle l'hôte jusqu'à ce qu'il réponde : « attend » dit pourquoi cela dure.
func rejoindre(c: String) -> void:
	hote = false
	code = c
	_relance = 0.0
	if directe:
		return
	_moi = str(_conf().get("prefixe", "")) + tirer(12)
	_appeler_service()


## Invité : la liaison n'a pas pris, ou s'est coupée ; on repart de zéro dans un instant.
func relancer() -> void:
	if pair != null:
		pair.close()
	pair = null
	_connexions.clear()
	_vers.clear()
	_relies.clear()
	_recomposer.clear()
	_sans_reponse = 0
	_relance = float(_conf().get("relance_s", 5.0)) / 2.0


## Invité pas encore relié : rappeler l'hôte de temps en temps, et dire ce qui bloque.
func _insister(d: float) -> void:
	if not _relies.is_empty():
		return
	if directe:
		if pair != null and pair.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			attend.emit("introuvable")
			relancer()
		_relance -= d
		if pair == null and _relance <= 0.0:
			var p := WebSocketMultiplayerPeer.new()
			if p.create_client("ws://%s:%d" % [code, PORT]) == OK:
				_adopter(p)
			else:
				attend.emit("introuvable")
				relancer()
		return
	if not _joignable() or _connexions.has(1) and _connexions[1]["repondu"]:
		return
	_relance -= d
	if _relance > 0.0:
		return
	_relance = float(_conf().get("relance_s", 5.0))
	_sans_reponse += 1
	if _sans_reponse > 2:
		attend.emit("introuvable" if _sans_reponse < 9 else "lien_perime")
	if _sans_reponse % 6 == 1:
		_proposer()             # une proposition vieillit : les chemins qu'elle annonce se referment
	else:
		_redire(1)


## Invité : une proposition neuve à l'hôte. Son nom de liaison donne aux deux le même numéro de joueur.
func _proposer() -> void:
	if pair != null:
		pair.close()
	_connexions.clear()
	_vers.clear()
	var lien := "dc_" + tirer(16).to_lower()
	var r := WebRTCMultiplayerPeer.new()
	r.create_client(numero_de(lien))
	_adopter(r)
	_connecter(1, str(_conf().get("prefixe", "")) + code, lien)
	_connexions[1]["pc"].create_offer()


static func numero_de(lien: String) -> int:
	return 2 + lien.sha256_text().left(7).hex_to_int()


func fermer() -> void:
	if pair != null:
		pair.close()
	pair = null
	for l in _lignes:
		l[0].raccrocher()
	_lignes.clear()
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
	arrive.emit(id)


func _sur_parti(id: int) -> void:
	_connexions.erase(id)
	_vers.erase(id)
	_recomposer.erase(id)
	if _relies.erase(id):
		parti.emit(id)


## Un grand message est en train d'arriver.
func recoit() -> bool:
	return not _recomposer.is_empty()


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
	if _recomposer[id].size() != v[0] * MORCEAU:
		_recomposer.erase(id)          # un morceau s'est perdu : le message est à redemander
		if not hote:
			attend.emit("liaison")
			relancer.call_deferred()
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
	_suivre_services(d)
	if not hote:
		_insister(d)
	if pair == null:
		return
	pair.poll()
	while pair != null and pair.get_available_packet_count() > 0:
		var id := pair.get_packet_peer()
		_lire(id, pair.get_packet())
	for id in _connexions.keys():
		if _relies.has(id):
			continue
		if not _connexions[id]["repondu"]:
			continue              # invité : l'hôte n'a pas encore vu la proposition
		_connexions[id]["attente"] += d
		if _connexions[id]["attente"] > _delai() or _connexions[id]["pc"].get_connection_state() == WebRTCPeerConnection.STATE_FAILED:
			_connexions.erase(id)
			if pair != null and pair.has_peer(id):
				pair.remove_peer(id)
			if not hote:
				attend.emit("liaison")
				relancer()
				return


# ------------------------------------------------------------------ mise en relation (web)
func _appeler_service() -> void:
	if _jeton == "":
		_jeton = tirer(10)
	_sans_service = 0.0
	_lignes = [[Relais.new(), 0.0]]
	for adresse in Donnees.ensemble.get("messagers", []):
		_lignes.append([Messager.new(str(adresse), code), 0.0])
	for i in _lignes.size():
		var l: RefCounted = _lignes[i][0]
		l.ouvert.connect(func(): _sur_ouvert(_lignes[i][0]))
		l.message.connect(_sur_service)
		# un service coupé, ou qui tient encore mon nom d'avant un rechargement, est rappelé plus tard
		l.coupe.connect(func(pris): _sur_coupe(i, pris))
		l.appeler(_moi, _jeton)


func _sur_coupe(i: int, pris: bool) -> void:
	_lignes[i][1] = float(_conf().get("reprise_s", 4.0))
	_pris = _pris + 1 if pris else 0
	if _pris >= int(_conf().get("nom_pris_max", 3)) and hote and not _joignable():
		attend.emit("nom_pris")


func _dire(type: String, dst: String, contenu: Dictionary) -> void:
	for l in _lignes:
		l[0].dire(type, dst, contenu)


## Redit à un appareil tout ce qu'on lui a déjà dit : un service a pu s'ouvrir, ou lui revenir, entre-temps.
func _redire(id: int) -> void:
	for m in _connexions[id]["dit"]:
		_dire(m[0], _vers[id], m[1])


func _joignable() -> bool:
	return _lignes.any(func(l): return l[0].pret)


func _suivre_services(d: float) -> void:
	for l in _lignes.duplicate():
		if l[1] > 0.0:
			l[1] -= d
			if l[1] <= 0.0:
				l[0].appeler(_moi, _jeton)
		l[0].suivre(d)
	if _lignes.is_empty() or _joignable() or _pris > 0:
		_sans_service = 0.0
		return
	_sans_service += d
	if _sans_service > float(_conf().get("sans_service_s", 10.0)):
		_sans_service = 0.0
		attend.emit("service")


func _sur_ouvert(ligne: RefCounted) -> void:
	_pris = 0
	if hote:
		# un autre onglet tenait peut-être encore cette partie : il la laisse au dernier venu. (Les
		# messageries n'ont que cela pour le savoir ; PeerJS, lui, refuse un nom déjà pris.)
		if ligne is Messager:
			ligne.dire("RELEVE", _moi, {"j": _jeton, "d": _depuis})
		prete.emit(code)
	elif _connexions.has(1):
		_redire(1)
	else:
		_relance = 0.0


## Les messages ont exactement la forme de ceux de la bibliothèque PeerJS (OFFER, ANSWER, CANDIDATE et
## leurs champs) : son service raccroche dès qu'un contenu n'a pas cette forme (constaté le 23/12).
## Le même message peut venir par plusieurs services : chacun se lit sans dommage deux fois.
func _sur_service(m: Dictionary) -> void:
	var c = m.get("payload")
	var src := str(m.get("src", ""))
	if not (c is Dictionary) or src == "":
		return
	var lien := str(c.get("connectionId", "")).left(64)
	var id := _numero(src)
	match str(m.get("type", "")):
		"RELEVE":
			if hote and src == _moi and str(c.get("j", "")) != _jeton and float(c.get("d", 0.0)) > _depuis:
				echec.emit("deja_ouverte")
		"OFFER":
			if hote and lien != "" and c.get("sdp") is Dictionary:
				_accueillir(src, lien, str(c["sdp"].get("sdp", "")))
		"ANSWER":
			if not hote and id > 0 and _connexions[id]["lien"] == lien and not _connexions[id]["repondu"] and c.get("sdp") is Dictionary:
				_connexions[id]["repondu"] = true
				_connexions[id]["pc"].set_remote_description("answer", str(c["sdp"].get("sdp", "")))
		"CANDIDATE":
			var x = c.get("candidate")
			if id == 0 or _connexions[id]["lien"] != lien or not _connexions[id]["repondu"] or not (x is Dictionary):
				return
			var chemin := str(x.get("candidate", ""))
			if not _connexions[id]["chemins"].has(chemin):
				_connexions[id]["chemins"][chemin] = true
				_connexions[id]["pc"].add_ice_candidate(str(x.get("sdpMid", "")), int(x.get("sdpMLineIndex", 0)), chemin)


func _numero(nom: String) -> int:
	for id in _vers:
		if _vers[id] == nom and _connexions.has(id):
			return id
	return 0


## Hôte : la proposition d'un invité. Répétée, on lui redit notre réponse ; neuve, elle remplace la
## précédente. S'il y a déjà trop de monde, c'est la partie qui le lui dira (ensemble._accueillir).
func _accueillir(src: String, lien: String, sdp: String) -> void:
	var avant := _numero(src)
	if avant > 0:
		if _connexions[avant]["lien"] == lien:
			if not _relies.has(avant):
				_redire(avant)
			return
		if pair.has_peer(avant):
			pair.remove_peer(avant)
		_sur_parti(avant)
	var id := numero_de(lien)
	if _connexions.size() >= 2 * int(Donnees.ensemble.get("joueurs_max", 4)) or _connexions.has(id):
		return
	_connecter(id, src, lien)
	_connexions[id]["repondu"] = true
	_connexions[id]["pc"].set_remote_description("offer", sdp)


func _connecter(id: int, nom: String, lien: String) -> void:
	var pc := WebRTCPeerConnection.new()
	var glace := {"iceServers": _serveurs()}
	if bool(Donnees.ensemble.get("relais_seulement", false)):
		glace["iceTransportPolicy"] = "relay"        # essais : comme si la liaison directe était impossible
	pc.initialize(glace)
	var dit := []
	pc.session_description_created.connect(func(type: String, sdp: String):
		pc.set_local_description(type, sdp)
		var c := {"sdp": {"type": type, "sdp": sdp}, "type": "data", "connectionId": lien}
		if type == "offer":
			c.merge({"label": lien, "reliable": true, "serialization": "binary"})
		dit.append(["OFFER" if type == "offer" else "ANSWER", c])
		_dire(dit[-1][0], nom, c))
	pc.ice_candidate_created.connect(func(m: String, i: int, n: String):
		dit.append(["CANDIDATE", {"candidate": {"candidate": n, "sdpMid": m, "sdpMLineIndex": i}, "type": "data", "connectionId": lien}])
		_dire("CANDIDATE", nom, dit[-1][1]))
	_vers[id] = nom
	_connexions[id] = {"pc": pc, "attente": 0.0, "lien": lien, "dit": dit, "repondu": false, "chemins": {}}
	pair.add_peer(pc, id)


## Les serveurs qui aident deux appareils à se trouver : annonceurs (STUN), puis relais (TURN), qui ne
## servent que si aucun chemin direct n'existe (téléphone en 4G, deux box différentes). Tout ce qui y
## passe est chiffré d'un joueur à l'autre.
func _serveurs() -> Array:
	var res := []
	var annonceurs: Array = Donnees.ensemble.get("annonceurs", [])
	if not annonceurs.is_empty():
		res.append({"urls": annonceurs})
	for r in Donnees.ensemble.get("relais", []):
		var nom := str(r.get("nom", ""))
		var mot := str(r.get("mot", ""))
		if r.has("secret"):
			# identifiants à durée limitée : l'heure de fin, signée du secret que publie le service
			nom = str(int(Time.get_unix_time_from_system()) + int(r.get("duree_s", 43200)))
			mot = Marshalls.raw_to_base64(Crypto.new().hmac_digest(HashingContext.HASH_SHA1,
				str(r["secret"]).to_utf8_buffer(), nom.to_utf8_buffer()))
		res.append({"urls": r["urls"], "username": nom, "credential": mot})
	return res
