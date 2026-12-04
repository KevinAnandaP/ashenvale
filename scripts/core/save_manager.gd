extends Node
## Layer-0 autoload: pure JSON persistence for hero save data and audio/camera settings.
## Intentionally has ZERO dependencies on other autoloads to prevent circular compile errors.

signal settings_changed()

const SAVE_PATH := "user://ashenvale_save.json"
const SETTINGS_PATH := "user://ashenvale_settings.json"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

const DISPLAY_MODES: Array[String] = ["windowed", "borderless", "fullscreen"]

var settings: Dictionary = {
	"master_volume": 0.9,
	"sfx_volume": 0.9,
	"ui_volume": 0.85,
	"mouse_sensitivity": 0.0028,
	"display_mode": "windowed",
	"resolution_index": 0,
	"bloom_strength": 0.35,
	"fog_strength": 0.35,
	"render_distance": 200,
}


func _ready() -> void:
	load_settings()
	call_deferred("apply_display_settings")


func apply_display_settings() -> void:
	var mode: String = str(settings.get("display_mode", "windowed"))
	var res_idx: int = clampi(int(settings.get("resolution_index", 0)), 0, RESOLUTIONS.size() - 1)
	var target_size: Vector2i = RESOLUTIONS[res_idx]

	match mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var screen_idx: int = DisplayServer.window_get_current_screen()
			var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
			var clamped_size := Vector2i(mini(target_size.x, usable.size.x), mini(target_size.y, usable.size.y))
			DisplayServer.window_set_size(clamped_size)
			var centered: Vector2i = usable.position + (usable.size - clamped_size) / 2
			DisplayServer.window_set_position(centered)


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
	if gm.has_method("capture_live_world_state"):
		gm.call("capture_live_world_state")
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


func notify_settings_changed() -> void:
	settings_changed.emit()


func save_settings() -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(settings, "\t"))
	file.close()
	settings_changed.emit()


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
