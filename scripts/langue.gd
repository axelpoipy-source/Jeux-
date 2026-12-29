class_name Langue
extends RefCounted
## Langue du jeu (Axel, 28/12 : « anglais, allemand, chinois, japonais, français »). Le français est écrit
## dans data/ et dans le code ; chaque autre langue est une table data/langues/<code>.json qui va du texte
## français à sa traduction. Donnees passe tout ce qu'il charge par traduire(), les phrases du code passent
## par t(). Un texte absent de la table reste en français ; tests/test_langues.gd les trouve tous.

const DOSSIER := "res://data/langues/"
const FICHIER := "user://langue.json"
const LANGUES := ["fr", "en", "de", "zh", "ja"]
## Chaque langue s'écrit dans sa langue : on la retrouve même sans lire celle du jeu.
const CHOIX := {"fr": "Français", "en": "English", "de": "Deutsch", "zh": "中文", "ja": "日本語"}
## Clés de data/ qui ne se lisent jamais à l'écran, même si leur valeur ressemble à une phrase.
const TECHNIQUES := ["bus", "id", "sprite", "touches"]
## Sous ces clés, un mot seul en minuscules se lit aussi (ailleurs, c'est un identifiant).
const NOMS := ["nom", "verbes", "nom_petit", "nom_sauvage", "gouvernement", "bonnes", "mots", "voir", "complements", "debuts", "fins", "auto"]

static var code := "fr"
static var imposee := ""      # par un test : la langue que charger() doit prendre
static var _table: Dictionary = {}
static var _propres: Dictionary = {}      # « clé|texte » : une traduction à part quand le même mot a deux sens


## À appeler avant de charger data/. La langue choisie par le joueur, sinon celle de son appareil ; une
## langue que le jeu n'a pas donne l'anglais. Tests et captures restent en français (« -- langue=en » pour changer).
static func preparer() -> void:
	prendre(_choisie())


static func _choisie() -> String:
	if imposee != "":
		return imposee
	for a in OS.get_cmdline_user_args():
		if a.begins_with("langue=") and a.trim_prefix("langue=") in LANGUES:
			return a.trim_prefix("langue=")
	if DisplayServer.get_name() == "headless" or "-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args():
		return "fr"
	var f := FileAccess.open(FICHIER, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary and str(d.get("langue", "")) in LANGUES:
			return str(d["langue"])
	var l := OS.get_locale_language()
	return l if l in LANGUES else "en"


static func prendre(l: String) -> void:
	code = l
	_table = {}
	_propres = {}
	if code != "fr":
		var d = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + code + ".json"))
		if d is Dictionary:
			_table = d.get("textes", {})
			_propres = d.get("propres", {})
	_poser_police()


## Le choix du joueur, gardé d'une partie à l'autre.
static func garder(l: String) -> void:
	var f := FileAccess.open(FICHIER, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"langue": l}))


## Nunito n'a ni chinois ni japonais : une police réduite aux signes du jeu la complète (outils/langues.py).
static func _poser_police() -> void:
	var police := load("res://assets/ui/police/nunito_gras.woff2") as FontFile
	if police == null:
		return
	var suite: Array[Font] = []
	for n in ([code, "noms"] if code in ["zh", "ja"] else ["noms"]):
		var chemin := "res://assets/ui/police/noto_%s.woff2" % n
		if ResourceLoader.exists(chemin):
			suite.append(load(chemin))
	police.fallbacks = suite


## Ce texte a-t-il sa traduction ? (les anciennes notes de mise à jour restent en français, et ne se montrent pas)
static func connu(texte: String) -> bool:
	return code == "fr" or _table.has(texte)


## Une phrase du code, dans la langue du joueur.
static func t(texte: String) -> String:
	return _table.get(texte, texte) if code != "fr" else texte


## Une phrase au singulier ou au pluriel, le nombre à sa place. Le français garde le singulier jusqu'à 2.
static func n(combien: float, un: String, plusieurs: String) -> String:
	var seul := combien < 2.0 if code == "fr" else is_equal_approx(combien, 1.0)
	return t(un if seul else plusieurs) % combien


## Un nom pris dans une phrase : en minuscules, sauf en allemand, où un nom garde sa majuscule.
static func bas(texte: String) -> String:
	return texte if code == "de" else texte.to_lower()


## « 1.5 » écrit avec la virgule du français et de l'allemand.
static func virgule(nombre: String) -> String:
	return nombre.replace(".", ",") if code in ["fr", "de"] else nombre


## Les morceaux entre lesquels une ligne peut se couper : les mots, avec leur espace ; en chinois et en
## japonais, chaque signe, une ponctuation restant avec celui d'avant.
static func morceaux(texte: String) -> PackedStringArray:
	var res := PackedStringArray()
	var mot := ""
	for i in texte.length():
		var c := texte.unicode_at(i)
		var large := c >= 0x2E80
		if large and mot != "" and not (texte[i] in "，。、；：！？）」』”…ーっゃゅょァィゥェォッャュョ々％") and not (mot[-1] in "（「『“"):
			res.append(mot)
			mot = ""
		elif not large and mot != "" and mot.unicode_at(mot.length() - 1) >= 0x2E80 and texte[i] != " " and not (mot[-1] in "（「『“"):
			res.append(mot)
			mot = ""
		mot += texte[i]
		if texte[i] == " ":
			res.append(mot)
			mot = ""
	if mot != "":
		res.append(mot)
	return res


## Traduit sur place tout ce qui se lit dans une table de data/.
static func traduire(d: Variant, cle := "", parent := "") -> Variant:
	if d is Dictionary:
		for k in d:
			var v = d[k]
			if (v is String or v is Dictionary or v is Array) and not (k in TECHNIQUES) and not str(k).begins_with("_") and not str(k).contains("note"):
				d[k] = traduire(v, str(k), cle)
	elif d is Array:
		if not d.is_empty() and (d[0] is float or d[0] is int):
			return d
		for i in d.size():
			if d[i] is String or d[i] is Dictionary or d[i] is Array:
				d[i] = traduire(d[i], cle, parent)
	elif d is String and _table.has(d) and (se_lit(d) or cle in NOMS or parent in NOMS):
		return _propres.get(cle + "|" + d, _table[d])
	return d


## Une phrase ou un nom propre, pas un identifiant (ceux-ci n'ont ni espace, ni accent, ni majuscule).
static func se_lit(s: String) -> bool:
	if s.contains(" ") or s.contains("%") or s.contains("{"):
		return true
	for i in s.length():
		var c := s.unicode_at(i)
		if c > 127 or (c >= 65 and c <= 90):
			return true
	return false
