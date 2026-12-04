extends Control
## Main Starting Menu for Ashenvale ARPG.
## Combines the live 3D Stylized Nature diorama with Alagard + Pixel UI Pack 3 styling,
## Settings modal (persisted via SaveManager), and transition.gdshader scene transitions.

const CHARACTER_CREATOR_SCENE := "res://scenes/character/character_creator.tscn"
const TUTORIAL_WORLD_SCENE := "res://scenes/world/tutorial_world.tscn"
const GAME_WORLD_SCENE := "res://scenes/world/open_world.tscn"

@onready var crest_icon: TextureRect = $Overlay/LeftCol/TitleGroup/CrestIcon
@onready var new_game_btn: Button = $Overlay/LeftCol/MenuBox/NewGameBtn
@onready var continue_btn: Button = $Overlay/LeftCol/MenuBox/ContinueBtn
@onready var settings_btn: Button = $Overlay/LeftCol/MenuBox/SettingsBtn
@onready var quit_btn: Button = $Overlay/LeftCol/MenuBox/QuitBtn
@onready var version_label: Label = $Overlay/BottomBar/VersionLabel

@onready var settings_overlay: ColorRect = $SettingsOverlay
@onready var settings_panel: PanelContainer = $SettingsOverlay/Center/SettingsPanel
@onready var render_dist_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/RenderDistRow/Slider
@onready var render_dist_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/RenderDistRow/Value
@onready var bloom_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/BloomRow/Slider
@onready var bloom_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/BloomRow/Value
@onready var fog_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/FogRow/Slider
@onready var fog_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/FogRow/Value
@onready var master_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/MasterRow/Slider
@onready var master_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/MasterRow/Value
@onready var sfx_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/SfxRow/Slider
@onready var sfx_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/SfxRow/Value
@onready var ui_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/UiRow/Slider
@onready var ui_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/UiRow/Value
@onready var sens_slider: HSlider = $SettingsOverlay/Center/SettingsPanel/Box/SensRow/Slider
@onready var sens_val: Label = $SettingsOverlay/Center/SettingsPanel/Box/SensRow/Value
@onready var display_mode_btn: Button = $SettingsOverlay/Center/SettingsPanel/Box/DisplayModeRow/ModeBtn
@onready var resolution_btn: Button = $SettingsOverlay/Center/SettingsPanel/Box/ResolutionRow/ResBtn
@onready var test_audio_btn: Button = $SettingsOverlay/Center/SettingsPanel/Box/BtnRow/TestAudioBtn
@onready var close_settings_btn: Button = $SettingsOverlay/Center/SettingsPanel/Box/BtnRow/CloseBtn


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UIThemeFactory.get_theme()
	crest_icon.texture = UIThemeFactory.make_winged_crest_gold()
	settings_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())

	_refresh_continue_state()
	_sync_settings_ui()
	settings_overlay.visible = false
	version_label.text = "v1.0  |  Godot 4.7.2  |  Milestone 6: Full ARPG, Forge, Alchemy, Bounties & Training Grounds"

	new_game_btn.pressed.connect(_on_new_game)
	continue_btn.pressed.connect(_on_continue)
	settings_btn.pressed.connect(_on_open_settings)
	quit_btn.pressed.connect(_on_quit)

	render_dist_slider.value_changed.connect(_on_render_dist_changed)
	bloom_slider.value_changed.connect(_on_bloom_changed)
	fog_slider.value_changed.connect(_on_fog_changed)
	master_slider.value_changed.connect(_on_master_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	ui_slider.value_changed.connect(_on_ui_changed)
	sens_slider.value_changed.connect(_on_sens_changed)
	display_mode_btn.pressed.connect(_on_cycle_display_mode)
	resolution_btn.pressed.connect(_on_cycle_resolution)
	test_audio_btn.pressed.connect(_on_test_audio)
	close_settings_btn.pressed.connect(_on_close_settings)

	UIThemeFactory.bind_button_sfx(self)
	if not continue_btn.disabled:
		continue_btn.grab_focus()
	else:
		new_game_btn.grab_focus()


func _input(event: InputEvent) -> void:
	var is_pad: bool = event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35)
	if is_pad and get_viewport().gui_get_focus_owner() == null:
		if settings_overlay.visible:
			render_dist_slider.grab_focus()
		elif not continue_btn.disabled:
			continue_btn.grab_focus()
		else:
			new_game_btn.grab_focus()
	if settings_overlay.visible:
		var back_pad: bool = event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and ((event as InputEventJoypadButton).button_index == JOY_BUTTON_B or (event as InputEventJoypadButton).button_index == JOY_BUTTON_START)
		if event.is_action_pressed("pause") or back_pad:
			_on_close_settings()
			get_viewport().set_input_as_handled()


func _refresh_continue_state() -> void:
	var has_save: bool = SaveManager.has_save()
	continue_btn.disabled = not has_save
	continue_btn.text = "Continue Adventure" if has_save else "Continue (No Hero Yet)"


func _sync_settings_ui() -> void:
	render_dist_slider.set_value_no_signal(float(SaveManager.settings.get("render_distance", 200)))
	bloom_slider.set_value_no_signal(float(SaveManager.settings.get("bloom_strength", 0.35)) * 100.0)
	fog_slider.set_value_no_signal(float(SaveManager.settings.get("fog_strength", 0.35)) * 100.0)
	master_slider.set_value_no_signal(float(SaveManager.settings.get("master_volume", 0.9)) * 100.0)
	sfx_slider.set_value_no_signal(float(SaveManager.settings.get("sfx_volume", 0.9)) * 100.0)
	ui_slider.set_value_no_signal(float(SaveManager.settings.get("ui_volume", 0.85)) * 100.0)
	sens_slider.set_value_no_signal(float(SaveManager.settings.get("mouse_sensitivity", 0.0028)) * 1000.0)
	_update_slider_labels()
	_update_display_buttons()


func _update_display_buttons() -> void:
	var mode: String = str(SaveManager.settings.get("display_mode", "windowed"))
	match mode:
		"fullscreen":
			display_mode_btn.text = "Fullscreen"
		"borderless":
			display_mode_btn.text = "Borderless"
		_:
			display_mode_btn.text = "Windowed"

	var res_idx: int = clampi(int(SaveManager.settings.get("resolution_index", 0)), 0, SaveManager.RESOLUTIONS.size() - 1)
	var res: Vector2i = SaveManager.RESOLUTIONS[res_idx]
	resolution_btn.text = "%d x %d" % [res.x, res.y]
	resolution_btn.disabled = (mode != "windowed")


func _on_cycle_display_mode() -> void:
	var cur: String = str(SaveManager.settings.get("display_mode", "windowed"))
	var idx: int = SaveManager.DISPLAY_MODES.find(cur)
	var next_idx: int = (idx + 1) % SaveManager.DISPLAY_MODES.size()
	SaveManager.settings["display_mode"] = SaveManager.DISPLAY_MODES[next_idx]
	SaveManager.apply_display_settings()
	_update_display_buttons()


func _on_cycle_resolution() -> void:
	var cur: int = int(SaveManager.settings.get("resolution_index", 0))
	SaveManager.settings["resolution_index"] = (cur + 1) % SaveManager.RESOLUTIONS.size()
	SaveManager.apply_display_settings()
	_update_display_buttons()


func _update_slider_labels() -> void:
	render_dist_val.text = "%dm" % int(round(render_dist_slider.value))
	var b_pct: int = int(round(bloom_slider.value))
	var f_pct: int = int(round(fog_slider.value))
	bloom_val.text = "Off" if b_pct <= 0 else ("%d%%" % b_pct)
	fog_val.text = "Off" if f_pct <= 0 else ("%d%%" % f_pct)
	master_val.text = "%d%%" % int(round(master_slider.value))
	sfx_val.text = "%d%%" % int(round(sfx_slider.value))
	ui_val.text = "%d%%" % int(round(ui_slider.value))
	sens_val.text = "%.1f" % sens_slider.value


func _on_new_game() -> void:
	SceneTransition.change_scene(CHARACTER_CREATOR_SCENE, 0.55)


func _on_continue() -> void:
	if SaveManager.load_game():
		var dest: String = GAME_WORLD_SCENE if (GameManager.tutorial_completed or GameManager.has_saved_world_state) else TUTORIAL_WORLD_SCENE
		SceneTransition.change_scene(dest, 0.55)


func _set_main_menu_focusable(enabled: bool) -> void:
	var fm: Control.FocusMode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	new_game_btn.focus_mode = fm
	continue_btn.focus_mode = fm
	settings_btn.focus_mode = fm
	quit_btn.focus_mode = fm


func _on_open_settings() -> void:
	AudioManager.play_ui("popup_open", -6.0)
	_sync_settings_ui()
	_set_main_menu_focusable(false)
	settings_overlay.visible = true
	render_dist_slider.grab_focus()


func _on_close_settings() -> void:
	SaveManager.save_settings()
	AudioManager.play_ui("popup_close", -6.0)
	settings_overlay.visible = false
	_set_main_menu_focusable(true)
	settings_btn.grab_focus()


func _on_test_audio() -> void:
	AudioManager.play_sfx("sword_swing", -4.0)


func _on_render_dist_changed(val: float) -> void:
	SaveManager.settings["render_distance"] = int(round(val))
	SaveManager.notify_settings_changed()
	_update_slider_labels()


func _on_bloom_changed(val: float) -> void:
	SaveManager.settings["bloom_strength"] = val / 100.0
	SaveManager.notify_settings_changed()
	_update_slider_labels()


func _on_fog_changed(val: float) -> void:
	SaveManager.settings["fog_strength"] = val / 100.0
	SaveManager.notify_settings_changed()
	_update_slider_labels()


func _on_master_changed(val: float) -> void:
	SaveManager.settings["master_volume"] = val / 100.0
	_update_slider_labels()


func _on_sfx_changed(val: float) -> void:
	SaveManager.settings["sfx_volume"] = val / 100.0
	_update_slider_labels()


func _on_ui_changed(val: float) -> void:
	SaveManager.settings["ui_volume"] = val / 100.0
	_update_slider_labels()


func _on_sens_changed(val: float) -> void:
	SaveManager.settings["mouse_sensitivity"] = val / 1000.0
	_update_slider_labels()


func _on_quit() -> void:
	get_tree().quit()
