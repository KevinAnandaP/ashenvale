extends Node
## Handles saving/loading the hero save file and user audio/camera settings.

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


func save_game() -> bool:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Could not open save file for writing.")
		return false
	file.store_string(JSON.stringify(GameManager.to_save_dict(), "\t"))
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		GameManager.from_save_dict(parsed as Dictionary)
		return true
	return false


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
