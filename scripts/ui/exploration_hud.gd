extends CanvasLayer
## Medieval Pixel-Art ARPG HUD styled with Alagard font + sliced Pixel UI Pack 3 (00/01/04.png).
## Features beveled bronze-framed pixel HP/Stamina/Mana/XP bars, stamina exhaustion feedback,
## ornate compass ribbon, winged-crest Biome Discovery Banners, and Esc Pause Menu.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var root_control: Control = $Root
@onready var vitals_panel: PanelContainer = $Root/Margin/TopLeft
@onready var star_icon: TextureRect = $Root/Margin/TopLeft/Box/HeaderRow/StarIcon
@onready var hero_name_lbl: Label = $Root/Margin/TopLeft/Box/HeaderRow/HeroTitle
@onready var heart_icon: TextureRect = $Root/Margin/TopLeft/Box/HpRow/HeartIcon
@onready var hp_bar: ProgressBar = $Root/Margin/TopLeft/Box/HpRow/HpBar
@onready var hp_val_lbl: Label = $Root/Margin/TopLeft/Box/HpRow/HpBar/Val
@onready var stam_bar: ProgressBar = $Root/Margin/TopLeft/Box/StamRow/StamBar
@onready var stam_val_lbl: Label = $Root/Margin/TopLeft/Box/StamRow/StamBar/Val
@onready var mana_bar: ProgressBar = $Root/Margin/TopLeft/Box/ManaRow/ManaBar
@onready var mana_val_lbl: Label = $Root/Margin/TopLeft/Box/ManaRow/ManaBar/Val
@onready var xp_bar: ProgressBar = $Root/Margin/TopLeft/Box/XpBar

@onready var compass_panel: PanelContainer = $Root/Margin/TopCenter/CompassPanel
@onready var compass_lbl: Label = $Root/Margin/TopCenter/CompassPanel/CompassLabel
@onready var time_lbl: Label = $Root/Margin/TopCenter/TimeLabel

@onready var biome_banner: VBoxContainer = $Root/BiomeBanner
@onready var biome_crest: TextureRect = $Root/BiomeBanner/BiomeCrest
@onready var biome_title: Label = $Root/BiomeBanner/BiomeTitle
@onready var biome_sub: Label = $Root/BiomeBanner/BiomeSub

@onready var toast_lbl: Label = $Root/ToastLabel

@onready var pause_overlay: ColorRect = $Root/PauseOverlay
@onready var pause_panel: PanelContainer = $Root/PauseOverlay/Center/PausePanel
@onready var resume_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/ResumeBtn
@onready var save_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/SaveBtn
@onready var torch_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/TorchBtn
@onready var time_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/TimeBtn
@onready var menu_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/MenuBtn

var _world: Node = null
var _player: PlayerController = null
var _toast_timer: float = 0.0
var _banner_tween: Tween = null
var _stam_fill_normal: StyleBoxTexture = null
var _stam_fill_exhausted: StyleBoxTexture = null


func _ready() -> void:
	root_control.theme = UIThemeFactory.get_theme()
	vitals_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	compass_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	pause_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())

	# Pixel UI Pack 3 icons & 9-sliced beveled fantasy status bars!
	star_icon.texture = UIThemeFactory.make_pixel_star()
	heart_icon.texture = UIThemeFactory.make_pixel_heart()
	biome_crest.texture = UIThemeFactory.make_winged_crest_gold()

	var bronze_bar_bg: StyleBoxTexture = UIThemeFactory.make_pixel_bar_bg(true)
	var steel_bar_bg: StyleBoxTexture = UIThemeFactory.make_pixel_bar_bg(false)
	_stam_fill_normal = UIThemeFactory.make_pixel_bar_fill("stamina")
	_stam_fill_exhausted = UIThemeFactory.make_pixel_bar_fill("exhausted")

	hp_bar.add_theme_stylebox_override("background", bronze_bar_bg)
	hp_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("red"))

	stam_bar.add_theme_stylebox_override("background", bronze_bar_bg)
	stam_bar.add_theme_stylebox_override("fill", _stam_fill_normal)

	mana_bar.add_theme_stylebox_override("background", steel_bar_bg)
	mana_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("mana"))

	xp_bar.add_theme_stylebox_override("background", steel_bar_bg)
	xp_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("xp"))

	pause_overlay.visible = false
	biome_banner.modulate.a = 0.0
	toast_lbl.visible = false

	GameManager.stats_changed.connect(_refresh_bars)
	GameManager.notification_requested.connect(_show_toast)

	resume_btn.pressed.connect(_on_resume)
	save_btn.pressed.connect(_on_save)
	torch_btn.pressed.connect(_on_toggle_torch)
	time_btn.pressed.connect(_on_advance_time)
	menu_btn.pressed.connect(_on_return_menu)

	UIThemeFactory.bind_button_sfx(root_control)
	_refresh_hero_header()
	_refresh_bars()


func bind_world(world_node: Node, player_node: PlayerController) -> void:
	_world = world_node
	_player = player_node
	if _world.has_signal("biome_changed"):
		_world.connect("biome_changed", _on_biome_changed)
	if _world.has_signal("time_of_day_updated"):
		_world.connect("time_of_day_updated", _on_time_updated)
	if _player != null:
		_player.pause_toggled.connect(_on_pause_toggled)
		_player.torch_state_changed.connect(_on_torch_changed)
		_player.stamina_exhausted_changed.connect(_on_stamina_exhausted_changed)


func _process(delta: float) -> void:
	if _player != null:
		var deg: float = fposmod(rad_to_deg(-_player.get_camera_yaw()), 360.0)
		var dir_str: String = _heading_to_cardinal(deg)
		var pos: Vector3 = _player.global_position
		compass_lbl.text = "%s   |   %d, %d" % [dir_str, int(round(pos.x)), int(round(pos.z))]

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_lbl.visible = false


func _heading_to_cardinal(deg: float) -> String:
	var dirs: PackedStringArray = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx: int = int(round(deg / 45.0)) % 8
	return dirs[idx]


func _refresh_hero_header() -> void:
	var p: Dictionary = GameManager.hero_profile
	var cid: String = str(p.get("hero_class", "vanguard"))
	var cls_name: String = str((GameManager.CLASS_CATALOG.get(cid, {"name": "Hero"}) as Dictionary).get("name", "Hero"))
	hero_name_lbl.text = "%s  —  Lvl %d %s" % [str(p.get("name", "Wanderer")), GameManager.level, cls_name]


func _refresh_bars() -> void:
	hp_bar.max_value = GameManager.max_hp
	hp_bar.value = GameManager.hp
	hp_val_lbl.text = "%d / %d" % [int(ceil(GameManager.hp)), int(GameManager.max_hp)]

	stam_bar.max_value = GameManager.max_stamina
	stam_bar.value = GameManager.stamina
	stam_val_lbl.text = "%d / %d" % [int(round(GameManager.stamina)), int(GameManager.max_stamina)]

	mana_bar.max_value = GameManager.max_mana
	mana_bar.value = GameManager.mana
	mana_val_lbl.text = "%d / %d" % [int(round(GameManager.mana)), int(GameManager.max_mana)]

	xp_bar.max_value = GameManager.xp_to_next
	xp_bar.value = GameManager.xp


func _on_stamina_exhausted_changed(exhausted: bool) -> void:
	stam_bar.add_theme_stylebox_override("fill", _stam_fill_exhausted if exhausted else _stam_fill_normal)
	stam_val_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42) if exhausted else Color(0.95, 0.96, 0.90))


func _on_biome_changed(b_name: String, b_sub: String) -> void:
	biome_title.text = b_name.to_upper()
	biome_sub.text = b_sub
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	biome_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(biome_banner, "modulate:a", 1.0, 0.45)
	_banner_tween.tween_interval(2.4)
	_banner_tween.tween_property(biome_banner, "modulate:a", 0.0, 0.75)


func _on_time_updated(label: String, is_night: bool) -> void:
	time_lbl.text = label + ("  [L: Light Torch]" if is_night else "  [N: Advance Time]")


func _on_torch_changed(enabled: bool) -> void:
	torch_btn.text = "Stow Torch [L]" if enabled else "Light Torch [L]"


func _show_toast(text: String) -> void:
	toast_lbl.text = text
	toast_lbl.visible = true
	_toast_timer = 2.6


func _on_pause_toggled(paused: bool) -> void:
	pause_overlay.visible = paused
	AudioManager.play_ui("popup_open" if paused else "popup_close", -6.0)


func _on_resume() -> void:
	if _player != null:
		_player.set_paused(false)


func _on_save() -> void:
	if SaveManager.save_game():
		_show_toast("Hero progress saved!")


func _on_toggle_torch() -> void:
	if _player != null:
		_player.toggle_torch()


func _on_advance_time() -> void:
	if _world != null and _world.has_method("advance_time_of_day"):
		_world.call("advance_time_of_day", 0.14)


func _on_return_menu() -> void:
	SaveManager.save_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneTransition.change_scene(MAIN_MENU_SCENE, 0.5)
