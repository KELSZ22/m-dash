extends RefCounted

const VERSION := 2


static func read(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 16384:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("version")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT]:
		return {}
	return data if version == 1 or version == VERSION else {}


static func write(path: String, data: Dictionary) -> bool:
	if path.is_empty():
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	data.version = VERSION
	var written := file.store_string(JSON.stringify(data))
	file.flush()
	var ok := written and file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(temp, path) == OK
