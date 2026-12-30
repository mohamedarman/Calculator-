class_name InventorySave
extends RefCounted
## Persists player cash, bag items, unlocked weapons, and health to user://marudham_save.json.
## Works on both Android and WebGL2 (IndexedDB).

const SAVE_PATH: String = "user://marudham_save.json"


static func save_state(money: int, bag: Dictionary, unlocked_weapons: Array[String], health: float) -> void:
	var data: Dictionary = {
		"money": money,
		"bag": bag,
		"unlocked_weapons": unlocked_weapons,
		"health": health,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


static func load_state() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary
