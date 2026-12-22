extends RefCounted
## Sauvegarde : écriture dans un fichier temporaire, relecture de contrôle, puis remplacement. L'avant-dernière reste en double.
const VERSION := 3
static var path := "user://partie.json"
static var recovered := false      # vrai si la dernière lecture a dû prendre la copie de secours

static func write(data: Dictionary) -> bool:
	var body := JSON.stringify(data)
	var text := JSON.stringify({"version": VERSION, "controle": body.sha256_text(), "partie": body})
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.flush()
	f.close()
	if _load(tmp).is_empty():
		push_warning("Sauvegarde relue différente, l'ancienne est conservée")
		return false
	# Une partie abîmée ne doit jamais écraser la bonne copie de secours.
	if not _load(path).is_empty():
		DirAccess.copy_absolute(_abs(path), _abs(path + ".tmp2"))
		DirAccess.rename_absolute(_abs(path + ".tmp2"), _abs(path + ".bak"))
	return DirAccess.rename_absolute(_abs(tmp), _abs(path)) == OK

## Rend {} si aucune partie n'est lisible.
static func read() -> Dictionary:
	recovered = false
	var d := _load(path)
	if not d.is_empty(): return d
	for p in [path + ".bak", path + ".tmp"]:
		d = _load(p)
		if not d.is_empty():
			recovered = true
			return d
	return {}

static func exists() -> bool: return not read().is_empty()

static func erase() -> void:
	for p in [path, path + ".bak", path + ".tmp", path + ".tmp2"]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(_abs(p))

static func _abs(p: String) -> String: return ProjectSettings.globalize_path(p)

static func _load(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var raw := FileAccess.get_file_as_bytes(p)
	var j := JSON.new()
	if raw.is_empty() or raw.has(0) or j.parse(raw.get_string_from_utf8()) != OK or not j.data is Dictionary: return {}
	var w: Dictionary = j.data
	if not w.get("partie") is String or w.get("controle") != w.partie.sha256_text(): return {}
	if j.parse(w.partie) != OK or not j.data is Dictionary: return {}
	return _migrate(j.data, int(w.get("version", 1)))

static func _migrate(d: Dictionary, v: int) -> Dictionary:
	if v > VERSION: return {}    # partie d'une version plus récente : illisible ici
	if v < 2: d["reputation"] = d.get("reputation", 0)
	if v < 3:
		d["defis"] = d.get("defis", {})
		d["difficulte"] = d.get("difficulte", 1)
	return d
