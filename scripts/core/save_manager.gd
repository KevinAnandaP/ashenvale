extends Node
## Layer-0 autoload: pure JSON persistence for hero save data and audio/camera settings.
## Intentionally has ZERO dependencies on other autoloads to prevent circular compile errors.

const SAVE_PATH := "user://ashenvale_save.json"
const SETTINGS_PATH := "user://ashenvale_settings.json"

var settings: Dictionary = {
	"master_volume": 0.9,
	"sfx_volume": 0.9,
	"ui_volume": 0.85,
	"mouse_sensitivity": 0.0028,
}


func _ready() -> void:
	load_settings()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_dict(data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Could not open save file for writing.")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_dict() -> Dictionary:
	if not has_save():
		return {}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func save_game() -> bool:
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("to_save_dict"):
		return false
	var data: Dictionary = gm.call("to_save_dict") as Dictionary
	return save_dict(data)


func load_game() -> bool:
	var data: Dictionary = load_dict()
	if data.is_empty():
		return false
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("from_save_dict"):
		return false
	gm.call("from_save_dict", data)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func save_settings() -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(settings, "\t"))
	file.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		var loaded: Dictionary = parsed as Dictionary
		for key in settings.keys():
			if loaded.has(key):
				settings[key] = loaded[key]
