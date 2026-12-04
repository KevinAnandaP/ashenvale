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

@onready var minimap_panel: PanelContainer = $Root/Margin/TopRight/MinimapPanel
@onready var minimap_canvas: WorldMapCanvas = $Root/Margin/TopRight/MinimapPanel/MinimapCanvas
@onready var minimap_footer: Label = $Root/Margin/TopRight/MinimapFooter
@onready var bottom_left_panel: PanelContainer = $Root/Margin/BottomLeft
@onready var weapon_lbl: Label = $Root/Margin/BottomLeft/Box/WeaponRow/WeaponLbl
@onready var offhand_lbl: Label = $Root/Margin/BottomLeft/Box/SubRow/OffhandLbl
@onready var gold_lbl: Label = $Root/Margin/BottomLeft/Box/SubRow/GoldLbl
@onready var hotbar_panel: PanelContainer = $Root/Margin/BottomCenter
@onready var buff_status_lbl: Label = $Root/Margin/BottomCenter/BarStack/BuffStatusLbl
@onready var extra_slots_row: HBoxContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots
@onready var slot_m1: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee1
@onready var slot_m1_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee1/Box/Name
@onready var slot_m2: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee2
@onready var slot_m2_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee2/Box/Name
@onready var slot_m3: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee3
@onready var slot_m3_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotMelee3/Box/Name
@onready var slot_g1: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim1
@onready var slot_g1_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim1/Box/Name
@onready var slot_g2: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim2
@onready var slot_g2_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim2/Box/Name
@onready var slot_g3: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim3
@onready var slot_g3_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim3/Box/Name
@onready var slot_g4: PanelContainer = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim4
@onready var slot_g4_lbl: Label = $Root/Margin/BottomCenter/BarStack/ExtraSlots/SlotGrim4/Box/Name
@onready var slot_lmb: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotLMB
@onready var slot_lmb_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotLMB/Box/Name
@onready var slot_rmb: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotRMB
@onready var slot_rmb_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotRMB/Box/Name
@onready var slot_block: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotBlock
@onready var slot_block_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotBlock/Box/Name
@onready var slot_parry: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotParry
@onready var slot_parry_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotParry/Box/Name
@onready var slot_s1: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotSkill1
@onready var slot_s1_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotSkill1/Box/Name
@onready var slot_s2: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotSkill2
@onready var slot_s2_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotSkill2/Box/Name
@onready var slot_pot: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotPotion
@onready var slot_pot_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotPotion/Box/Name
@onready var controls_panel: PanelContainer = $Root/Margin/ControlsHint
@onready var crosshair_dot: ColorRect = $Root/CrosshairDot
@onready var interact_panel: PanelContainer = $Root/InteractPrompt
@onready var interact_lbl: Label = $Root/InteractPrompt/Label

@onready var map_overlay: ColorRect = $Root/MapOverlay
@onready var map_panel: PanelContainer = $Root/MapOverlay/Margin/MapPanel
@onready var close_map_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/TopBar/CloseMapBtn
@onready var full_map_canvas: WorldMapCanvas = $Root/MapOverlay/Margin/MapPanel/VBox/Body/MapFrame/FullMapCanvas
@onready var hero_loc_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/HeroLocLbl
@onready var hover_name_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/HoverNameLbl
@onready var hover_detail_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/HoverDetailLbl
@onready var hover_dist_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/HoverDistLbl
@onready var zoom_out_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/ZoomRow/ZoomOutBtn
@onready var zoom_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/ZoomRow/ZoomLbl
@onready var zoom_in_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/ZoomRow/ZoomInBtn
@onready var center_hero_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/CenterHeroBtn
@onready var clear_wp_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/ClearWpBtn
@onready var reset_view_btn: Button = $Root/MapOverlay/Margin/MapPanel/VBox/Body/Sidebar/ResetViewBtn

@onready var biome_banner: VBoxContainer = $Root/BiomeBanner
@onready var biome_crest: TextureRect = $Root/BiomeBanner/BiomeCrest
@onready var biome_title: Label = $Root/BiomeBanner/BiomeTitle
@onready var biome_sub: Label = $Root/BiomeBanner/BiomeSub

@onready var toast_lbl: Label = $Root/ToastLabel

@onready var pause_overlay: ColorRect = $Root/PauseOverlay
@onready var pause_center: CenterContainer = $Root/PauseOverlay/Center
@onready var pause_panel: PanelContainer = $Root/PauseOverlay/Center/PausePanel
@onready var resume_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/ResumeBtn
@onready var settings_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/SettingsBtn
@onready var save_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/SaveBtn
@onready var torch_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/TorchBtn
@onready var time_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/TimeBtn
@onready var menu_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/MenuBtn

@onready var settings_margin: MarginContainer = $Root/PauseOverlay/SettingsMargin
@onready var settings_panel: PanelContainer = $Root/PauseOverlay/SettingsMargin/SettingsPanel
@onready var render_dist_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/RenderDistRow/Slider
@onready var render_dist_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/RenderDistRow/Value
@onready var bloom_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/BloomRow/Slider
@onready var bloom_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/BloomRow/Value
@onready var fog_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/FogRow/Slider
@onready var fog_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/FogRow/Value
@onready var master_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/MasterRow/Slider
@onready var master_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/MasterRow/Value
@onready var sfx_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/SfxRow/Slider
@onready var sfx_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/SfxRow/Value
@onready var ui_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/UiRow/Slider
@onready var ui_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/UiRow/Value
@onready var sens_slider: HSlider = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/SensRow/Slider
@onready var sens_val: Label = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/SensRow/Value
@onready var display_mode_btn: Button = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/DisplayModeRow/ModeBtn
@onready var resolution_btn: Button = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/ResolutionRow/ResBtn
@onready var reset_settings_btn: Button = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/BtnRow/ResetBtn
@onready var back_settings_btn: Button = $Root/PauseOverlay/SettingsMargin/SettingsPanel/Box/BtnRow/BackBtn

@onready var boss_bar_panel: PanelContainer = $Root/BossBarPanel
@onready var boss_name_lbl: Label = $Root/BossBarPanel/Box/HeaderRow/BossName
@onready var boss_title_lbl: Label = $Root/BossBarPanel/Box/HeaderRow/BossTitle
@onready var boss_hp_val_lbl: Label = $Root/BossBarPanel/Box/HeaderRow/BossHpVal
@onready var boss_hp_bar: ProgressBar = $Root/BossBarPanel/Box/BossHpBar
@onready var boss_break_bar: ProgressBar = $Root/BossBarPanel/Box/BossBreakBar
@onready var boss_break_lbl: Label = $Root/BossBarPanel/Box/BossBreakBar/Val

@onready var death_overlay: ColorRect = $Root/DeathOverlay
@onready var death_panel: PanelContainer = $Root/DeathOverlay/Center/DeathPanel
@onready var respawn_btn: Button = $Root/DeathOverlay/Center/DeathPanel/Box/RespawnBtn

var _world: Node = null
var _player: PlayerController = null
var _toast_timer: float = 0.0
var _banner_tween: Tween = null
var _stam_fill_normal: StyleBoxTexture = null
var _stam_fill_exhausted: StyleBoxTexture = null
var _parry_style_normal: StyleBoxFlat = null
var _parry_style_active: StyleBoxFlat = null
var _parry_style_riposte: StyleBoxFlat = null
var _boss_break_fill_guard: StyleBoxFlat = null
var _boss_break_fill_broken: StyleBoxFlat = null
var _current_biome_name: String = "Ashenvale Outpost"
var _has_waypoint: bool = false
var _waypoint_pos := Vector2.ZERO


func _ready() -> void:
	root_control.theme = UIThemeFactory.get_theme()
	var compact_hud_style: StyleBoxTexture = UIThemeFactory.make_compact_hud_panel_style()
	vitals_panel.add_theme_stylebox_override("panel", compact_hud_style)
	compass_panel.add_theme_stylebox_override("panel", compact_hud_style)
	bottom_left_panel.add_theme_stylebox_override("panel", compact_hud_style)
	hotbar_panel.add_theme_stylebox_override("panel", compact_hud_style)
	controls_panel.add_theme_stylebox_override("panel", compact_hud_style)
	interact_panel.add_theme_stylebox_override("panel", compact_hud_style)
	minimap_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_minimap_frame_style())
	pause_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	settings_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	map_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	boss_bar_panel.add_theme_stylebox_override("panel", compact_hud_style)
	death_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())

	var slot_style := StyleBoxFlat.new()
	slot_style.bg_color = Color(0.08, 0.08, 0.11, 0.90)
	slot_style.border_width_left = 2
	slot_style.border_width_top = 2
	slot_style.border_width_right = 2
	slot_style.border_width_bottom = 2
	slot_style.border_color = Color(0.56, 0.44, 0.25, 0.92)
	slot_style.corner_radius_top_left = 3
	slot_style.corner_radius_top_right = 3
	slot_style.corner_radius_bottom_right = 3
	slot_style.corner_radius_bottom_left = 3
	for s_panel in [slot_lmb, slot_rmb, slot_block, slot_s1, slot_s2, slot_pot]:
		(s_panel as PanelContainer).add_theme_stylebox_override("panel", slot_style)

	# Dedicated Active Parry [B] & Riposte Counter indicator styles!
	_parry_style_normal = slot_style.duplicate() as StyleBoxFlat
	_parry_style_normal.bg_color = Color(0.06, 0.10, 0.16, 0.92)
	_parry_style_normal.border_color = Color(0.46, 0.84, 1.0, 0.94)
	_parry_style_active = slot_style.duplicate() as StyleBoxFlat
	_parry_style_active.bg_color = Color(0.10, 0.28, 0.38, 0.96)
	_parry_style_active.border_color = Color(0.74, 0.98, 1.0, 1.0)
	_parry_style_riposte = slot_style.duplicate() as StyleBoxFlat
	_parry_style_riposte.bg_color = Color(0.28, 0.18, 0.04, 0.96)
	_parry_style_riposte.border_color = Color(1.0, 0.86, 0.28, 1.0)
	slot_parry.add_theme_stylebox_override("panel", _parry_style_normal)

	# Distinct crimson-bronze martial frame for the 3 Melee Weapon Arts ([Z]/[Y]/[H])!
	var melee_style: StyleBoxFlat = slot_style.duplicate() as StyleBoxFlat
	melee_style.bg_color = Color(0.16, 0.07, 0.06, 0.92)
	melee_style.border_color = Color(0.92, 0.54, 0.24, 0.95)
	for m_panel in [slot_m1, slot_m2, slot_m3]:
		(m_panel as PanelContainer).add_theme_stylebox_override("panel", melee_style)

	# Distinct amethyst-gold arcane frame for the 4 Grimoire Off-Hand Spell slots ([1]-[4])!
	var grim_style: StyleBoxFlat = slot_style.duplicate() as StyleBoxFlat
	grim_style.bg_color = Color(0.11, 0.07, 0.18, 0.92)
	grim_style.border_color = Color(0.74, 0.50, 0.98, 0.95)
	for g_panel in [slot_g1, slot_g2, slot_g3]:
		(g_panel as PanelContainer).add_theme_stylebox_override("panel", grim_style)
	var aegis_style: StyleBoxFlat = slot_style.duplicate() as StyleBoxFlat
	aegis_style.bg_color = Color(0.18, 0.14, 0.05, 0.94)
	aegis_style.border_color = Color(1.0, 0.84, 0.34, 0.98)
	slot_g4.add_theme_stylebox_override("panel", aegis_style)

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

	boss_hp_bar.add_theme_stylebox_override("background", bronze_bar_bg)
	boss_hp_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("red"))

	var break_bg := StyleBoxFlat.new()
	break_bg.bg_color = Color(0.08, 0.07, 0.08, 0.92)
	break_bg.border_width_left = 1
	break_bg.border_width_top = 1
	break_bg.border_width_right = 1
	break_bg.border_width_bottom = 1
	break_bg.border_color = Color(0.55, 0.44, 0.24, 0.90)
	break_bg.corner_radius_top_left = 2
	break_bg.corner_radius_top_right = 2
	break_bg.corner_radius_bottom_right = 2
	break_bg.corner_radius_bottom_left = 2

	_boss_break_fill_guard = StyleBoxFlat.new()
	_boss_break_fill_guard.bg_color = Color(0.95, 0.74, 0.18, 0.98)
	_boss_break_fill_guard.corner_radius_top_left = 2
	_boss_break_fill_guard.corner_radius_top_right = 2
	_boss_break_fill_guard.corner_radius_bottom_right = 2
	_boss_break_fill_guard.corner_radius_bottom_left = 2

	_boss_break_fill_broken = StyleBoxFlat.new()
	_boss_break_fill_broken.bg_color = Color(0.32, 0.92, 1.0, 0.98)
	_boss_break_fill_broken.corner_radius_top_left = 2
	_boss_break_fill_broken.corner_radius_top_right = 2
	_boss_break_fill_broken.corner_radius_bottom_right = 2
	_boss_break_fill_broken.corner_radius_bottom_left = 2

	boss_break_bar.add_theme_stylebox_override("background", break_bg)
	boss_break_bar.add_theme_stylebox_override("fill", _boss_break_fill_guard)
	boss_bar_panel.visible = false
	death_overlay.visible = false

	pause_overlay.visible = false
	settings_margin.visible = false
	map_overlay.visible = false
	biome_banner.modulate.a = 0.0
	toast_lbl.visible = false

	GameManager.stats_changed.connect(_refresh_bars)
	GameManager.weapon_changed.connect(_refresh_combat_loadout)
	GameManager.offhand_changed.connect(_on_offhand_changed)
	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.potion_changed.connect(_on_potion_changed)
	GameManager.level_up.connect(_on_level_up)
	GameManager.interact_prompt_changed.connect(_on_interact_prompt_changed)
	GameManager.notification_requested.connect(_show_toast)
	GameManager.boss_encounter_started.connect(_on_boss_started)
	GameManager.boss_hp_updated.connect(_on_boss_hp_updated)
	GameManager.boss_break_updated.connect(_on_boss_break_updated)
	GameManager.boss_encounter_ended.connect(_on_boss_ended)
	GameManager.boss_defeated_changed.connect(_on_boss_defeated_map)
	GameManager.player_died.connect(_on_player_died)
	respawn_btn.pressed.connect(_on_respawn_pressed)

	resume_btn.pressed.connect(_on_resume)
	settings_btn.pressed.connect(_on_open_settings)
	save_btn.pressed.connect(_on_save)
	torch_btn.pressed.connect(_on_toggle_torch)
	time_btn.pressed.connect(_on_advance_time)
	menu_btn.pressed.connect(_on_return_menu)

	render_dist_slider.value_changed.connect(_on_render_dist_changed)
	bloom_slider.value_changed.connect(_on_bloom_changed)
	fog_slider.value_changed.connect(_on_fog_changed)
	master_slider.value_changed.connect(_on_master_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	ui_slider.value_changed.connect(_on_ui_changed)
	sens_slider.value_changed.connect(_on_sens_changed)
	display_mode_btn.pressed.connect(_on_cycle_display_mode)
	resolution_btn.pressed.connect(_on_cycle_resolution)
	reset_settings_btn.pressed.connect(_on_reset_settings)
	back_settings_btn.pressed.connect(_on_close_settings)

	minimap_canvas.minimap_clicked.connect(_on_minimap_clicked)
	full_map_canvas.waypoint_changed.connect(_on_waypoint_changed)
	full_map_canvas.hover_info_changed.connect(_on_map_hover_info)
	close_map_btn.pressed.connect(_on_close_map_btn)
	zoom_in_btn.pressed.connect(_on_zoom_in)
	zoom_out_btn.pressed.connect(_on_zoom_out)
	center_hero_btn.pressed.connect(_on_center_hero)
	clear_wp_btn.pressed.connect(_on_clear_waypoint)
	reset_view_btn.pressed.connect(_on_reset_map_view)
	clear_wp_btn.disabled = true

	UIThemeFactory.bind_button_sfx(root_control)
	_sync_settings_ui()
	_refresh_hero_header()
	_refresh_bars()
	_refresh_combat_loadout(GameManager.get_equipped_weapon())
	_on_gold_changed(GameManager.gold)
	_on_potion_changed(GameManager.potions)


func bind_world(world_node: Node, player_node: PlayerController) -> void:
	_world = world_node
	_player = player_node
	if _world.has_signal("biome_changed"):
		_world.connect("biome_changed", _on_biome_changed)
	if _world.has_signal("time_of_day_updated"):
		_world.connect("time_of_day_updated", _on_time_updated)
	if _player != null:
		_player.pause_toggled.connect(_on_pause_toggled)
		_player.map_toggled.connect(_on_map_toggled)
		_player.torch_state_changed.connect(_on_torch_changed)
		_player.stamina_exhausted_changed.connect(_on_stamina_exhausted_changed)
		_player.combat_state_updated.connect(_on_combat_state_updated)
		_player.parry_state_updated.connect(_on_parry_state_updated)
		_player.melee_skills_updated.connect(_on_melee_skills_updated)
		_player.grimoire_state_updated.connect(_on_grimoire_state_updated)
		_player.buff_state_updated.connect(_on_buff_state_updated)
		_on_torch_changed(_player.is_torch_enabled())
		_on_parry_state_updated(0.0, false, false)
		_on_melee_skills_updated(0.0, 0.0, 0.0, _player.has_melee_weapon_equipped())
		_on_grimoire_state_updated(0.0, 0.0, 0.0, 0.0, false, 0.0, GameManager.has_book_equipped())
		_on_buff_state_updated(0.0, 0.0, 0.0)

	# Wire baked terrain relief texture & world landmarks into BOTH Minimap & Full Map!
	if _world != null and _world.has_method("get_map_texture"):
		var map_tex: Texture2D = _world.call("get_map_texture") as Texture2D
		var markers: Array[Dictionary] = []
		var raw_markers: Variant = _world.call("get_map_markers")
		if raw_markers is Array:
			for m in (raw_markers as Array):
				if m is Dictionary:
					markers.append(m as Dictionary)
		var wsize: float = float(_world.call("get_world_size"))
		minimap_canvas.setup_map(map_tex, wsize, markers)
		full_map_canvas.setup_map(map_tex, wsize, markers)


func _process(delta: float) -> void:
	if _player != null:
		var deg: float = fposmod(rad_to_deg(-_player.get_camera_yaw()), 360.0)
		var dir_str: String = _heading_to_cardinal(deg)
		var pos: Vector3 = _player.global_position
		var cam_yaw: float = _player.get_camera_yaw()
		var face_yaw: float = _player.get_facing_yaw()

		if _has_waypoint:
			var wp_dist: int = int(round(Vector2(pos.x, pos.z).distance_to(_waypoint_pos)))
			compass_lbl.text = "%s | %d, %d | WP %dm" % [dir_str, int(round(pos.x)), int(round(pos.z)), wp_dist]
			minimap_footer.text = "WP: %dm  [M]" % wp_dist
		else:
			compass_lbl.text = "%s  |  %d, %d" % [dir_str, int(round(pos.x)), int(round(pos.z))]
			minimap_footer.text = "[M] World Map"

		minimap_canvas.update_player(pos, face_yaw, cam_yaw)
		if map_overlay.visible:
			full_map_canvas.update_player(pos, face_yaw, cam_yaw)
			hero_loc_lbl.text = "%s\nCoords: %d, %d" % [_current_biome_name, int(round(pos.x)), int(round(pos.z))]
			zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))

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
	_current_biome_name = b_name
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
	if not paused and settings_margin.visible:
		SaveManager.save_settings()
	pause_overlay.visible = paused
	pause_center.visible = paused
	settings_margin.visible = false
	pause_overlay.color = Color(0.03, 0.04, 0.06, 0.65)
	crosshair_dot.visible = not paused and not map_overlay.visible
	AudioManager.play_ui("popup_open" if paused else "popup_close", -6.0)


func _on_open_settings() -> void:
	_sync_settings_ui()
	pause_center.visible = false
	settings_margin.visible = true
	# Keep overlay super light while in Settings so you see live Bloom & Fog changes in the world!
	pause_overlay.color = Color(0.03, 0.04, 0.06, 0.14)
	AudioManager.play_ui("popup_open", -6.0)


func _on_close_settings() -> void:
	SaveManager.save_settings()
	settings_margin.visible = false
	pause_center.visible = true
	pause_overlay.color = Color(0.03, 0.04, 0.06, 0.65)
	AudioManager.play_ui("popup_close", -6.0)


func _sync_settings_ui() -> void:
	render_dist_slider.set_value_no_signal(float(SaveManager.settings.get("render_distance", 200)))
	bloom_slider.set_value_no_signal(float(SaveManager.settings.get("bloom_strength", 0.35)) * 100.0)
	fog_slider.set_value_no_signal(float(SaveManager.settings.get("fog_strength", 0.35)) * 100.0)
	master_slider.set_value_no_signal(float(SaveManager.settings.get("master_volume", 0.9)) * 100.0)
	sfx_slider.set_value_no_signal(float(SaveManager.settings.get("sfx_volume", 0.9)) * 100.0)
	ui_slider.set_value_no_signal(float(SaveManager.settings.get("ui_volume", 0.85)) * 100.0)
	sens_slider.set_value_no_signal(float(SaveManager.settings.get("mouse_sensitivity", 0.0028)) * 1000.0)
	_update_settings_labels()
	_update_display_buttons()


func _update_settings_labels() -> void:
	render_dist_val.text = "%dm" % int(round(render_dist_slider.value))
	var b_pct: int = int(round(bloom_slider.value))
	var f_pct: int = int(round(fog_slider.value))
	bloom_val.text = "Off" if b_pct <= 0 else ("%d%%" % b_pct)
	fog_val.text = "Off" if f_pct <= 0 else ("%d%%" % f_pct)
	master_val.text = "%d%%" % int(round(master_slider.value))
	sfx_val.text = "%d%%" % int(round(sfx_slider.value))
	ui_val.text = "%d%%" % int(round(ui_slider.value))
	sens_val.text = "%.1f" % sens_slider.value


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


func _on_render_dist_changed(val: float) -> void:
	SaveManager.settings["render_distance"] = int(round(val))
	SaveManager.notify_settings_changed()
	_update_settings_labels()


func _on_bloom_changed(val: float) -> void:
	SaveManager.settings["bloom_strength"] = val / 100.0
	SaveManager.notify_settings_changed()
	_update_settings_labels()


func _on_fog_changed(val: float) -> void:
	SaveManager.settings["fog_strength"] = val / 100.0
	SaveManager.notify_settings_changed()
	_update_settings_labels()


func _on_master_changed(val: float) -> void:
	SaveManager.settings["master_volume"] = val / 100.0
	_update_settings_labels()


func _on_sfx_changed(val: float) -> void:
	SaveManager.settings["sfx_volume"] = val / 100.0
	_update_settings_labels()


func _on_ui_changed(val: float) -> void:
	SaveManager.settings["ui_volume"] = val / 100.0
	_update_settings_labels()


func _on_sens_changed(val: float) -> void:
	SaveManager.settings["mouse_sensitivity"] = val / 1000.0
	_update_settings_labels()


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


func _on_reset_settings() -> void:
	SaveManager.settings["render_distance"] = 200
	SaveManager.settings["bloom_strength"] = 0.35
	SaveManager.settings["fog_strength"] = 0.35
	SaveManager.settings["master_volume"] = 0.9
	SaveManager.settings["sfx_volume"] = 0.9
	SaveManager.settings["ui_volume"] = 0.85
	SaveManager.settings["mouse_sensitivity"] = 0.0028
	SaveManager.notify_settings_changed()
	_sync_settings_ui()
	_show_toast("Settings reset to defaults")


func _on_resume() -> void:
	if _player != null:
		_player.set_paused(false)


func _on_save() -> void:
	if SaveManager.save_game():
		AudioManager.play_ui("select", -5.0)
		_show_toast("Progress & location saved!")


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


func _on_map_toggled(is_open: bool) -> void:
	map_overlay.visible = is_open
	crosshair_dot.visible = not is_open and not pause_overlay.visible
	AudioManager.play_ui("popup_open" if is_open else "popup_close", -6.0)
	if is_open and _player != null:
		full_map_canvas.update_player(_player.global_position, _player.get_facing_yaw(), _player.get_camera_yaw())
		hero_loc_lbl.text = "%s\nCoords: %d, %d" % [
			_current_biome_name,
			int(round(_player.global_position.x)),
			int(round(_player.global_position.z)),
		]
		zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))


func _on_minimap_clicked() -> void:
	if _player != null:
		_player.set_map_open(true)


func _on_close_map_btn() -> void:
	if _player != null:
		_player.set_map_open(false)


func _on_waypoint_changed(active: bool, wpos: Vector2) -> void:
	_has_waypoint = active
	_waypoint_pos = wpos
	minimap_canvas.set_waypoint(active, wpos)
	full_map_canvas.set_waypoint(active, wpos)
	clear_wp_btn.disabled = not active
	AudioManager.play_ui("select" if active else "cancel", -7.0)
	if active:
		_show_toast("Waypoint placed at (%d, %d)" % [int(round(wpos.x)), int(round(wpos.y))])
	else:
		_show_toast("Waypoint cleared.")


func _on_map_hover_info(title: String, detail: String, wpos: Vector2, dist_m: float) -> void:
	hover_name_lbl.text = title
	hover_detail_lbl.text = "%s\nCoords: %d, %d" % [detail, int(round(wpos.x)), int(round(wpos.y))]
	hover_dist_lbl.text = "Distance: %dm" % int(round(dist_m))


func _on_zoom_in() -> void:
	full_map_canvas.adjust_zoom(0.40)
	zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))


func _on_zoom_out() -> void:
	full_map_canvas.adjust_zoom(-0.40)
	zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))


func _on_center_hero() -> void:
	if full_map_canvas.get_zoom() < 1.6:
		full_map_canvas.adjust_zoom(1.8 - full_map_canvas.get_zoom())
	full_map_canvas.center_on_player()
	zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))


func _on_clear_waypoint() -> void:
	if _has_waypoint:
		_on_waypoint_changed(false, Vector2.ZERO)


func _on_reset_map_view() -> void:
	full_map_canvas.reset_full_view()
	zoom_lbl.text = "100%"


func _refresh_combat_loadout(w: Dictionary) -> void:
	var wname: String = str(w.get("name", "Weapon"))
	var dmg: int = int(w.get("damage", 18))
	var arch: String = str(w.get("archetype", "melee"))
	var style: String = str(w.get("style", arch))
	weapon_lbl.text = "%s (%d)" % [wname, dmg]

	match style:
		"bow":
			slot_lmb_lbl.text = "Shot"
			slot_rmb_lbl.text = "Volley"
			crosshair_dot.color = Color(1.0, 0.94, 0.52, 0.95)
		"staff_nature":
			slot_lmb_lbl.text = "Briar"
			slot_rmb_lbl.text = "Bramble"
			crosshair_dot.color = Color(0.46, 0.98, 0.54, 0.95)
		"staff_star":
			slot_lmb_lbl.text = "Starbolt"
			slot_rmb_lbl.text = "Starfall"
			crosshair_dot.color = Color(0.68, 0.95, 1.0, 0.98)
		"wand_ember":
			slot_lmb_lbl.text = "Ember"
			slot_rmb_lbl.text = "Magma"
			crosshair_dot.color = Color(1.0, 0.58, 0.20, 0.98)
		"staff", "wand":
			slot_lmb_lbl.text = "Bolt"
			slot_rmb_lbl.text = "Nova"
			crosshair_dot.color = Color(0.84, 0.62, 1.0, 0.95)
		"claw":
			slot_lmb_lbl.text = "Shred"
			slot_rmb_lbl.text = "Frenzy"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"fist":
			slot_lmb_lbl.text = "Box"
			slot_rmb_lbl.text = "Slam"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"dagger":
			slot_lmb_lbl.text = "Flurry"
			slot_rmb_lbl.text = "Lunge"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"axe":
			slot_lmb_lbl.text = "Chop"
			slot_rmb_lbl.text = "Split"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"hammer":
			slot_lmb_lbl.text = "Crush"
			slot_rmb_lbl.text = "Quake"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"spear":
			slot_lmb_lbl.text = "Thrust"
			slot_rmb_lbl.text = "Impale"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"halberd":
			slot_lmb_lbl.text = "Sweep"
			slot_rmb_lbl.text = "Cleave"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"greatsword":
			slot_lmb_lbl.text = "Cleave"
			slot_rmb_lbl.text = "Slam"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		"katana":
			slot_lmb_lbl.text = "Iaido"
			slot_rmb_lbl.text = "Flash"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)
		_:
			slot_lmb_lbl.text = "Slash"
			slot_rmb_lbl.text = "Dash"
			crosshair_dot.color = Color(1.0, 0.96, 0.82, 0.60)

	var is_melee: bool = arch != "ranged" and arch != "magic" and style != "bow" and not style.begins_with("staff") and not style.begins_with("wand")
	slot_m1.visible = is_melee
	slot_m2.visible = is_melee
	slot_m3.visible = is_melee
	_on_offhand_changed(GameManager.equipped_offhand_id)


func _on_offhand_changed(off_id: String) -> void:
	var has_book: bool = false
	if off_id.is_empty() or not GameManager.SHIELD_CATALOG.has(off_id):
		offhand_lbl.text = "Off-Hand: None [C]"
		offhand_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.95))
		slot_block_lbl.text = "Guard"
	else:
		var sdata: Dictionary = GameManager.SHIELD_CATALOG[off_id] as Dictionary
		var kind: String = str(sdata.get("kind", "shield"))
		has_book = (kind == "book")
		if has_book:
			offhand_lbl.text = "%s [1-4]" % str(sdata.get("name", "Grimoire"))
			offhand_lbl.add_theme_color_override("font_color", Color(0.86, 0.68, 1.0, 1.0))
			slot_block_lbl.text = "Guard"
		else:
			offhand_lbl.text = "%s [C]" % str(sdata.get("name", "Shield"))
			offhand_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.95))
			slot_block_lbl.text = "Shield" if kind == "shield" else "Guard"
	slot_g1.visible = has_book
	slot_g2.visible = has_book
	slot_g3.visible = has_book
	slot_g4.visible = has_book
	_sync_extra_slots_row()


func _sync_extra_slots_row() -> void:
	extra_slots_row.visible = slot_m1.visible or slot_g1.visible


func _on_gold_changed(new_gold: int) -> void:
	gold_lbl.text = "%dg" % new_gold


func _on_potion_changed(new_count: int) -> void:
	slot_pot_lbl.text = "Pot x%d" % new_count
	slot_pot.modulate = Color(1.0, 1.0, 1.0, 1.0) if new_count > 0 else Color(0.55, 0.55, 0.58, 0.72)


func _on_level_up(_new_level: int) -> void:
	_refresh_hero_header()
	_refresh_bars()


func _on_interact_prompt_changed(prompt: String) -> void:
	interact_panel.visible = not prompt.is_empty()
	interact_lbl.text = prompt


func _on_combat_state_updated(s1_cd: float, _s1_max: float, s2_cd: float, _s2_max: float, is_blocking: bool) -> void:
	if s1_cd > 0.05:
		slot_s1_lbl.text = "%.1fs" % s1_cd
		slot_s1.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_s1_lbl.text = "Ignis"
		slot_s1.modulate = Color.WHITE

	if s2_cd > 0.05:
		slot_s2_lbl.text = "%.1fs" % s2_cd
		slot_s2.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_s2_lbl.text = "Storm"
		slot_s2.modulate = Color.WHITE

	slot_block.modulate = Color(1.18, 1.12, 0.85, 1.0) if is_blocking else Color.WHITE


func _on_parry_state_updated(parry_cd: float, parry_active: bool, riposte_ready: bool) -> void:
	if riposte_ready:
		slot_parry_lbl.text = "RIPOSTE"
		slot_parry_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
		slot_parry.add_theme_stylebox_override("panel", _parry_style_riposte)
		slot_parry.modulate = Color(1.20, 1.14, 0.88, 1.0)
	elif parry_active:
		slot_parry_lbl.text = "DEFLECT"
		slot_parry_lbl.add_theme_color_override("font_color", Color(0.76, 0.98, 1.0))
		slot_parry.add_theme_stylebox_override("panel", _parry_style_active)
		slot_parry.modulate = Color(1.18, 1.24, 1.28, 1.0)
	elif parry_cd > 0.05:
		slot_parry_lbl.text = "%.1fs" % parry_cd
		slot_parry_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90))
		slot_parry.add_theme_stylebox_override("panel", _parry_style_normal)
		slot_parry.modulate = Color(0.58, 0.58, 0.64, 0.80)
	else:
		slot_parry_lbl.text = "Parry"
		slot_parry_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.94))
		slot_parry.add_theme_stylebox_override("panel", _parry_style_normal)
		slot_parry.modulate = Color.WHITE


func _on_melee_skills_updated(m1_cd: float, m2_cd: float, m3_cd: float, has_melee: bool) -> void:
	slot_m1.visible = has_melee
	slot_m2.visible = has_melee
	slot_m3.visible = has_melee
	_sync_extra_slots_row()

	if m1_cd > 0.05:
		slot_m1_lbl.text = "%.1fs" % m1_cd
		slot_m1.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_m1_lbl.text = "Cyclone"
		slot_m1.modulate = Color.WHITE

	if m2_cd > 0.05:
		slot_m2_lbl.text = "%.1fs" % m2_cd
		slot_m2.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_m2_lbl.text = "Lunge"
		slot_m2.modulate = Color.WHITE

	if m3_cd > 0.05:
		slot_m3_lbl.text = "%.1fs" % m3_cd
		slot_m3.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_m3_lbl.text = "Breaker"
		slot_m3.modulate = Color.WHITE


func _on_grimoire_state_updated(g1_cd: float, g2_cd: float, g3_cd: float, g4_cd: float, haste_active: bool, aegis_timer: float, has_book: bool) -> void:
	var show_tome: bool = has_book or GameManager.has_book_equipped()
	slot_g1.visible = show_tome
	slot_g2.visible = show_tome
	slot_g3.visible = show_tome
	slot_g4.visible = show_tome
	_sync_extra_slots_row()

	if g1_cd > 0.05:
		slot_g1_lbl.text = "%.1fs" % g1_cd
		slot_g1.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_g1_lbl.text = "Mend"
		slot_g1.modulate = Color.WHITE

	if g2_cd > 0.05:
		slot_g2_lbl.text = "%.1fs" % g2_cd
		slot_g2.modulate = Color(0.68, 1.12, 0.88, 1.0) if haste_active else Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_g2_lbl.text = "Haste"
		slot_g2.modulate = Color(0.75, 1.18, 0.96, 1.0) if haste_active else Color.WHITE

	if g3_cd > 0.05:
		slot_g3_lbl.text = "%.1fs" % g3_cd
		slot_g3.modulate = Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_g3_lbl.text = "Vortex"
		slot_g3.modulate = Color.WHITE

	var aegis_on: bool = aegis_timer > 0.05
	if g4_cd > 0.05:
		slot_g4_lbl.text = "%.1fs" % g4_cd
		slot_g4.modulate = Color(1.18, 1.08, 0.72, 1.0) if aegis_on else Color(0.58, 0.56, 0.60, 0.78)
	else:
		slot_g4_lbl.text = "Aegis"
		slot_g4.modulate = Color(1.25, 1.15, 0.78, 1.0) if aegis_on else Color.WHITE


func _on_buff_state_updated(aegis_timer: float, aegis_shield_hp: float, haste_timer: float) -> void:
	var parts: PackedStringArray = PackedStringArray()
	if aegis_timer > 0.05:
		var sh_str: String = "SHIELD %d" % int(ceil(aegis_shield_hp)) if aegis_shield_hp > 0.5 else "30% DR"
		parts.append("AEGIS %ds (%s | +35%% ATK | REGEN | +PARRY)" % [int(ceil(aegis_timer)), sh_str])
	if haste_timer > 0.05:
		parts.append("HASTE %ds" % int(ceil(haste_timer)))
	if parts.is_empty():
		buff_status_lbl.visible = false
	else:
		buff_status_lbl.text = "  •  ".join(parts)
		buff_status_lbl.visible = true


func _on_boss_started(b_name: String, b_title: String, hp_val: float, max_hp_val: float) -> void:
	boss_name_lbl.text = b_name.to_upper()
	boss_title_lbl.text = b_title
	boss_hp_bar.max_value = maxf(1.0, max_hp_val)
	boss_hp_bar.value = hp_val
	boss_hp_val_lbl.text = "%d / %d" % [int(ceil(hp_val)), int(round(max_hp_val))]
	boss_bar_panel.modulate = Color.WHITE
	boss_bar_panel.visible = true


func _on_boss_hp_updated(hp_val: float, max_hp_val: float, phase: int) -> void:
	boss_hp_bar.max_value = maxf(1.0, max_hp_val)
	boss_hp_bar.value = hp_val
	boss_hp_val_lbl.text = "%d / %d" % [int(ceil(hp_val)), int(round(max_hp_val))]
	if phase >= 2:
		boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.24))
		boss_bar_panel.modulate = Color(1.12, 0.96, 0.92)
	else:
		boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))


func _on_boss_break_updated(break_val: float, break_max: float, is_broken: bool, recovery_ratio: float) -> void:
	if is_broken:
		boss_break_bar.max_value = 1.0
		boss_break_bar.value = clampf(recovery_ratio, 0.0, 1.0)
		boss_break_bar.add_theme_stylebox_override("fill", _boss_break_fill_broken)
		boss_break_lbl.text = "GUARD BROKEN!  1.5x DMG"
		boss_break_lbl.add_theme_color_override("font_color", Color(0.06, 0.14, 0.20, 1.0))
	else:
		boss_break_bar.max_value = maxf(1.0, break_max)
		boss_break_bar.value = clampf(break_val, 0.0, break_max)
		boss_break_bar.add_theme_stylebox_override("fill", _boss_break_fill_guard)
		boss_break_lbl.text = "GUARD  %d / %d" % [int(ceil(break_val)), int(round(break_max))]
		boss_break_lbl.add_theme_color_override("font_color", Color(0.14, 0.09, 0.03, 1.0))


func _on_boss_ended(victory: bool, b_name: String) -> void:
	boss_bar_panel.visible = false
	if victory:
		_on_biome_changed("BOSS VANQUISHED", "%s has fallen — Shrine Rematch unlocked!" % b_name)


func _on_boss_defeated_map(boss_id: String) -> void:
	if minimap_canvas != null and minimap_canvas.has_method("mark_boss_cleared"):
		minimap_canvas.call("mark_boss_cleared", boss_id)
	if full_map_canvas != null and full_map_canvas.has_method("mark_boss_cleared"):
		full_map_canvas.call("mark_boss_cleared", boss_id)


func _on_player_died() -> void:
	boss_bar_panel.visible = false
	pause_overlay.visible = false
	map_overlay.visible = false
	crosshair_dot.visible = false
	death_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_respawn_pressed() -> void:
	AudioManager.play_ui("select", -5.0)
	death_overlay.visible = false
	crosshair_dot.visible = true
	if _world != null and _world.has_method("respawn_player_at_outpost"):
		_world.call("respawn_player_at_outpost")
