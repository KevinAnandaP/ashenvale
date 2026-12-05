extends CanvasLayer
## Medieval Pixel-Art ARPG HUD styled with Alagard font + sliced Pixel UI Pack 3 (00/01/04.png).
## Features beveled bronze-framed pixel HP/Stamina/Mana/XP bars, stamina exhaustion feedback,
## ornate compass ribbon, winged-crest Biome Discovery Banners, and Esc Pause Menu.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const OPEN_WORLD_SCENE := "res://scenes/world/open_world.tscn"
const TUTORIAL_WORLD_SCENE := "res://scenes/world/tutorial_world.tscn"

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
@onready var weapon_swap_tag: Label = $Root/Margin/BottomLeft/Box/WeaponRow/SwapTag
@onready var offhand_lbl: Label = $Root/Margin/BottomLeft/Box/SubRow/OffhandLbl
@onready var gold_lbl: Label = $Root/Margin/BottomLeft/Box/SubRow/GoldLbl
@onready var hotbar_panel: PanelContainer = $Root/Margin/BottomCenter
@onready var buff_status_lbl: Label = $Root/Margin/BottomCenter/BarStack/BuffStatusLbl
@onready var slot_a0: PanelContainer = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned0
@onready var slot_a0_key: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned0/Box/Key
@onready var slot_a0_lbl: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned0/Box/Name
@onready var slot_a1: PanelContainer = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned1
@onready var slot_a1_key: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned1/Box/Key
@onready var slot_a1_lbl: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned1/Box/Name
@onready var slot_a2: PanelContainer = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned2
@onready var slot_a2_key: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned2/Box/Key
@onready var slot_a2_lbl: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned2/Box/Name
@onready var slot_a3: PanelContainer = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned3
@onready var slot_a3_key: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned3/Box/Key
@onready var slot_a3_lbl: Label = $Root/Margin/BottomCenter/BarStack/AttunedSlots/SlotAttuned3/Box/Name
@onready var slot_lmb: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotLMB
@onready var slot_lmb_key: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotLMB/Box/Key
@onready var slot_lmb_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotLMB/Box/Name
@onready var slot_rmb: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotRMB
@onready var slot_rmb_key: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotRMB/Box/Key
@onready var slot_rmb_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotRMB/Box/Name
@onready var slot_block: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotBlock
@onready var slot_block_key: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotBlock/Box/Key
@onready var slot_block_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotBlock/Box/Name
@onready var slot_parry: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotParry
@onready var slot_parry_key: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotParry/Box/Key
@onready var slot_parry_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotParry/Box/Name
@onready var slot_pot: PanelContainer = $Root/Margin/BottomCenter/BarStack/Slots/SlotPotion
@onready var slot_pot_key: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotPotion/Box/Key
@onready var slot_pot_lbl: Label = $Root/Margin/BottomCenter/BarStack/Slots/SlotPotion/Box/Name
@onready var controls_panel: PanelContainer = $Root/Margin/ControlsHint
@onready var controls_lbl: Label = $Root/Margin/ControlsHint/Label
@onready var crosshair_dot: ColorRect = $Root/CrosshairDot
@onready var interact_panel: PanelContainer = $Root/InteractPrompt
@onready var interact_lbl: Label = $Root/InteractPrompt/Label

@onready var map_overlay: ColorRect = $Root/MapOverlay
@onready var map_panel: PanelContainer = $Root/MapOverlay/Margin/MapPanel
@onready var map_hint_lbl: Label = $Root/MapOverlay/Margin/MapPanel/VBox/TopBar/HintLbl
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
@onready var loadout_btn: Button = $Root/PauseOverlay/Center/PausePanel/Box/LoadoutBtn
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

@onready var loadout_overlay: ColorRect = $Root/LoadoutOverlay
@onready var loadout_panel: PanelContainer = $Root/LoadoutOverlay/Center/LoadoutPanel
@onready var close_loadout_btn: Button = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/TopRow/CloseLoadoutBtn
@onready var pick_slot_0: Button = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/SlotRow/PickSlot0
@onready var pick_slot_1: Button = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/SlotRow/PickSlot1
@onready var pick_slot_2: Button = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/SlotRow/PickSlot2
@onready var pick_slot_3: Button = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/SlotRow/PickSlot3
@onready var combat_skill_list: VBoxContainer = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/Columns/CombatCol/CombatList
@onready var spell_skill_list: VBoxContainer = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/Columns/SpellCol/SpellList
@onready var desc_panel: PanelContainer = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/DescPanel
@onready var skill_desc_lbl: Label = $Root/LoadoutOverlay/Center/LoadoutPanel/Box/DescPanel/SkillDescLbl

var _world: Node = null
var _player: PlayerController = null
var _toast_timer: float = 0.0
var _banner_tween: Tween = null
var _stam_fill_normal: StyleBoxTexture = null
var _stam_fill_exhausted: StyleBoxTexture = null
var _parry_style_normal: StyleBoxFlat = null
var _parry_style_active: StyleBoxFlat = null
var _parry_style_riposte: StyleBoxFlat = null
var _combat_slot_style: StyleBoxFlat = null
var _combat_slot_lt_style: StyleBoxFlat = null
var _spell_slot_style: StyleBoxFlat = null
var _spell_slot_lt_style: StyleBoxFlat = null
var _boss_break_fill_guard: StyleBoxFlat = null
var _boss_break_fill_broken: StyleBoxFlat = null
var _current_biome_name: String = "Ashenvale Outpost"
var _has_waypoint: bool = false
var _waypoint_pos := Vector2.ZERO
var _using_gamepad: bool = false
var _lt_active: bool = false
var _selected_loadout_slot: int = 0
var _last_attuned_cds := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _last_has_melee: bool = true
var _last_has_book: bool = false
var _last_aegis_active: bool = false
var _last_haste_active: bool = false
var _rpg_modals: RPGModals = null
var _inv_pause_btn: Button = null
var _world_jump_btn: Button = null
var _is_tutorial_mode: bool = false
var _quest_panel: PanelContainer = null
var _quest_header_lbl: Label = null
var _quest_list_box: VBoxContainer = null


func _ready() -> void:
	add_to_group("exploration_hud")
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
	loadout_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	desc_panel.add_theme_stylebox_override("panel", compact_hud_style)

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
	for s_panel in [slot_lmb, slot_rmb, slot_block, slot_pot]:
		(s_panel as PanelContainer).add_theme_stylebox_override("panel", slot_style)

	# Dedicated Active Parry & Riposte Counter indicator styles!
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

	# 4-Slot Attuned Skill styles (normal + bright LT-held Xbox palette highlight!)
	_combat_slot_style = slot_style.duplicate() as StyleBoxFlat
	_combat_slot_style.bg_color = Color(0.16, 0.08, 0.06, 0.92)
	_combat_slot_style.border_color = Color(0.92, 0.54, 0.24, 0.95)
	_combat_slot_lt_style = slot_style.duplicate() as StyleBoxFlat
	_combat_slot_lt_style.bg_color = Color(0.28, 0.14, 0.06, 0.98)
	_combat_slot_lt_style.border_color = Color(1.0, 0.86, 0.36, 1.0)

	_spell_slot_style = slot_style.duplicate() as StyleBoxFlat
	_spell_slot_style.bg_color = Color(0.11, 0.07, 0.18, 0.92)
	_spell_slot_style.border_color = Color(0.74, 0.50, 0.98, 0.95)
	_spell_slot_lt_style = slot_style.duplicate() as StyleBoxFlat
	_spell_slot_lt_style.bg_color = Color(0.20, 0.12, 0.32, 0.98)
	_spell_slot_lt_style.border_color = Color(0.96, 0.82, 1.0, 1.0)

	slot_a0.add_theme_stylebox_override("panel", _combat_slot_style)
	slot_a1.add_theme_stylebox_override("panel", _combat_slot_style)
	slot_a2.add_theme_stylebox_override("panel", _spell_slot_style)
	slot_a3.add_theme_stylebox_override("panel", _spell_slot_style)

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
	loadout_overlay.visible = false

	pause_overlay.visible = false
	settings_margin.visible = false
	map_overlay.visible = false
	biome_banner.modulate.a = 0.0
	toast_lbl.visible = false

	GameManager.stats_changed.connect(_refresh_bars)
	GameManager.weapon_changed.connect(_refresh_combat_loadout)
	GameManager.offhand_changed.connect(_on_offhand_changed)
	GameManager.loadout_changed.connect(_on_loadout_changed)
	GameManager.inventory_changed.connect(_refresh_gold_and_weight)
	GameManager.quests_changed.connect(_refresh_quest_tracker)
	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.potion_changed.connect(_on_potion_changed)
	GameManager.flask_changed.connect(_on_flask_changed)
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
	loadout_btn.pressed.connect(_on_open_loadout_from_pause)
	settings_btn.pressed.connect(_on_open_settings)
	save_btn.pressed.connect(_on_save)
	torch_btn.pressed.connect(_on_toggle_torch)
	time_btn.pressed.connect(_on_advance_time)
	menu_btn.pressed.connect(_on_return_menu)

	close_loadout_btn.pressed.connect(_on_close_loadout_btn)
	pick_slot_0.pressed.connect(func(): _select_loadout_slot(0))
	pick_slot_1.pressed.connect(func(): _select_loadout_slot(1))
	pick_slot_2.pressed.connect(func(): _select_loadout_slot(2))
	pick_slot_3.pressed.connect(func(): _select_loadout_slot(3))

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

	# Inject Inventory & Gear + Training/Ashenvale buttons cleanly into Pause Menu
	var pause_box: Node = resume_btn.get_parent()
	if pause_box != null:
		_inv_pause_btn = Button.new()
		_inv_pause_btn.text = "Inventory & Gear [I]"
		_inv_pause_btn.custom_minimum_size = Vector2(0, 42)
		_inv_pause_btn.pressed.connect(func() -> void: open_rpg_modal("inventory"))
		pause_box.add_child(_inv_pause_btn)
		pause_box.move_child(_inv_pause_btn, loadout_btn.get_index() + 1)

		_world_jump_btn = Button.new()
		_world_jump_btn.text = "Training Grounds"
		_world_jump_btn.custom_minimum_size = Vector2(0, 42)
		_world_jump_btn.pressed.connect(_on_world_jump_pressed)
		pause_box.add_child(_world_jump_btn)
		pause_box.move_child(_world_jump_btn, menu_btn.get_index())

	# Live Active Quest Tracker Card (compact panel beneath Top-Left Vitals!)
	_build_quest_tracker_hud()

	# Controller-first RPG Modals (Inventory, Blacksmith Forge, Alchemy Apothecary, Bounty Board)
	_rpg_modals = RPGModals.new()
	root_control.add_child(_rpg_modals)
	_rpg_modals.modal_state_changed.connect(_on_rpg_modal_state_changed)

	UIThemeFactory.bind_button_sfx(root_control)
	_sync_settings_ui()
	_refresh_hero_header()
	_refresh_bars()
	_refresh_combat_loadout(GameManager.get_equipped_weapon())
	_refresh_gold_and_weight()
	_refresh_quest_tracker()
	_on_flask_changed(GameManager.potions, GameManager.max_potions)
	_refresh_input_glyphs()
	_rebuild_loadout_lists()


func _build_quest_tracker_hud() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_compact_hud_panel_style())
	_quest_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_quest_panel.offset_left = 14.0
	_quest_panel.offset_top = 136.0
	_quest_panel.offset_right = 274.0
	_quest_panel.offset_bottom = 180.0
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(_quest_panel)
	# Keep below fullscreen overlays (Pause / Map / Loadout / RPGModals / Death)
	root_control.move_child(_quest_panel, 1)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_child(vbox)

	_quest_header_lbl = Label.new()
	_quest_header_lbl.text = "ACTIVE BOUNTIES"
	_quest_header_lbl.add_theme_font_size_override("font_size", 14)
	_quest_header_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))
	_quest_header_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_quest_header_lbl)

	_quest_list_box = VBoxContainer.new()
	_quest_list_box.add_theme_constant_override("separation", 3)
	_quest_list_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_quest_list_box)


func _refresh_quest_tracker() -> void:
	if _quest_panel == null or _quest_list_box == null:
		return
	if _is_tutorial_mode:
		_quest_panel.visible = false
		return
	_quest_panel.visible = true

	for child in _quest_list_box.get_children():
		child.queue_free()

	var any_ready: bool = false
	var shown: int = 0
	for qid in GameManager.active_quests:
		if not GameManager.QUEST_CATALOG.has(qid) or GameManager.completed_quests.has(qid):
			continue
		var q: Dictionary = GameManager.QUEST_CATALOG[qid] as Dictionary
		var prog: Dictionary = GameManager.get_quest_progress(qid)
		var cur: int = int(prog["current"])
		var tgt: int = int(prog["target"])
		var ready: bool = bool(prog["ready"])
		if ready:
			any_ready = true
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(236.0, 0.0)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ready:
			lbl.text = "✓ %s\n   [FINISHED — Claim at Rowan!]" % str(q["title"])
			lbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.56))
		else:
			lbl.text = "• %s (%d/%d)" % [str(q["title"]), cur, tgt]
			lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.84))
		_quest_list_box.add_child(lbl)
		shown += 1

	# Also surface any unaccepted bounty that is ALREADY completed by exploration!
	for qid in GameManager.QUEST_ORDER:
		if GameManager.completed_quests.has(qid) or GameManager.active_quests.has(qid):
			continue
		var prog: Dictionary = GameManager.get_quest_progress(qid)
		if bool(prog["ready"]):
			any_ready = true
			var q: Dictionary = GameManager.QUEST_CATALOG[qid] as Dictionary
			var rlbl := Label.new()
			rlbl.add_theme_font_size_override("font_size", 12)
			rlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rlbl.custom_minimum_size = Vector2(236.0, 0.0)
			rlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rlbl.text = "✓ %s\n   [FINISHED — Claim at Rowan!]" % str(q["title"])
			rlbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.56))
			_quest_list_box.add_child(rlbl)
			shown += 1

	if shown == 0:
		var remaining: int = GameManager.QUEST_ORDER.size() - GameManager.completed_quests.size()
		var hint := Label.new()
		hint.add_theme_font_size_override("font_size", 12)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(236.0, 0.0)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if remaining <= 0:
			hint.text = "★ All %d Ashenvale Bounties Completed!" % GameManager.QUEST_ORDER.size()
			hint.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
		else:
			hint.text = "• Talk to Rowan at Outpost\n  (%d bounties available)" % remaining
			hint.add_theme_color_override("font_color", Color(0.84, 0.86, 0.80))
		_quest_list_box.add_child(hint)

	if any_ready:
		_quest_header_lbl.text = "★ QUEST COMPLETE — CLAIM!"
		_quest_header_lbl.add_theme_color_override("font_color", Color(0.52, 1.0, 0.58))
		_quest_panel.modulate = Color(1.06, 1.16, 0.96, 1.0)
	else:
		_quest_header_lbl.text = "ACTIVE BOUNTIES"
		_quest_header_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))
		_quest_panel.modulate = Color.WHITE


func set_tutorial_mode(enabled: bool) -> void:
	_is_tutorial_mode = enabled
	minimap_panel.visible = not enabled
	if _quest_panel != null:
		_quest_panel.visible = not enabled
	if _world_jump_btn != null:
		_world_jump_btn.text = "Skip Tutorial -> Enter Ashenvale" if enabled else "Visit Training Grounds"


func open_rpg_modal(mode: String, tab: int = 0) -> void:
	if _rpg_modals == null:
		return
	if _rpg_modals.is_modal_open() and _rpg_modals.get_active_mode() == mode:
		_rpg_modals.close_modal()
		return
	if _player != null:
		_player.set_rpg_modal_open(true)
	_rpg_modals.set_using_gamepad(_using_gamepad)
	_rpg_modals.open_modal(mode, tab)


func _on_rpg_modal_state_changed(is_open: bool) -> void:
	if _player != null:
		_player.set_rpg_modal_open(is_open)
	crosshair_dot.visible = not is_open and not pause_overlay.visible and not map_overlay.visible and not loadout_overlay.visible
	if not is_open:
		_refresh_combat_loadout(GameManager.get_equipped_weapon())
		_refresh_gold_and_weight()
		_refresh_bars()


func _on_world_jump_pressed() -> void:
	if _player != null:
		_player.set_paused(false)
	if _is_tutorial_mode:
		GameManager.tutorial_completed = true
		GameManager.restore_full_vitals()
		SaveManager.save_game()
		SceneTransition.change_scene(OPEN_WORLD_SCENE, 0.5)
	else:
		SaveManager.save_game()
		SceneTransition.change_scene(TUTORIAL_WORLD_SCENE, 0.5)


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
		_player.loadout_toggled.connect(_on_loadout_toggled)
		_player.inventory_requested.connect(func() -> void: open_rpg_modal("inventory"))
		_player.torch_state_changed.connect(_on_torch_changed)
		_player.stamina_exhausted_changed.connect(_on_stamina_exhausted_changed)
		_player.parry_state_updated.connect(_on_parry_state_updated)
		_player.attuned_skills_updated.connect(_on_attuned_skills_updated)
		_player.buff_state_updated.connect(_on_buff_state_updated)
		_player.input_mode_changed.connect(_on_input_mode_changed)
		_player.skill_modifier_changed.connect(_on_skill_modifier_changed)
		_on_torch_changed(_player.is_torch_enabled())
		_on_parry_state_updated(0.0, false, false)
		_on_attuned_skills_updated(_player.get_attuned_cooldowns(), _player.has_melee_weapon_equipped(), GameManager.has_book_equipped(), false, false, false)
		_on_buff_state_updated(0.0, 0.0, 0.0)
		_on_input_mode_changed(_player.is_using_gamepad())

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
		var map_tag: String = "[Back]" if _using_gamepad else "[M]"

		if _has_waypoint:
			var wp_dist: int = int(round(Vector2(pos.x, pos.z).distance_to(_waypoint_pos)))
			compass_lbl.text = "%s | %d, %d | WP %dm" % [dir_str, int(round(pos.x)), int(round(pos.z)), wp_dist]
			minimap_footer.text = "WP: %dm  %s" % [wp_dist, map_tag]
		else:
			compass_lbl.text = "%s  |  %d, %d" % [dir_str, int(round(pos.x)), int(round(pos.z))]
			minimap_footer.text = "%s World Map" % map_tag

		minimap_canvas.update_player(pos, face_yaw, cam_yaw)
		if map_overlay.visible:
			var pads: Array[int] = Input.get_connected_joypads()
			if not pads.is_empty():
				var dev: int = pads[0]
				var ls := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
				if ls.length() > 0.18:
					if not _using_gamepad:
						_on_input_mode_changed(true)
					var norm_ls: float = clampf((ls.length() - 0.18) / 0.82, 0.0, 1.0)
					full_map_canvas.move_pad_cursor(ls.normalized() * (norm_ls * norm_ls), delta)
				var ry: float = Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
				var rt: float = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT)
				var lt: float = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)
				var z_delta: float = 0.0
				if absf(ry) > 0.20:
					z_delta -= ry * 2.1
				if rt > 0.25:
					z_delta += rt * 2.2
				if lt > 0.25:
					z_delta -= lt * 2.2
				if absf(z_delta) > 0.05:
					if not _using_gamepad:
						_on_input_mode_changed(true)
					full_map_canvas.adjust_zoom(z_delta * delta)
			full_map_canvas.update_player(pos, face_yaw, cam_yaw)
			hero_loc_lbl.text = "%s\nCoords: %d, %d" % [_current_biome_name, int(round(pos.x)), int(round(pos.z))]
			zoom_lbl.text = "%d%%" % int(round(full_map_canvas.get_zoom() * 100.0))

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_lbl.visible = false


func _input(event: InputEvent) -> void:
	if _rpg_modals != null and _rpg_modals.is_modal_open():
		return
	# Intercept Xbox Controller & Esc inputs for Full World Map, Settings sub-menu, Loadout LB/RB, & focus recovery!
	if pause_overlay.visible and settings_margin.visible and event.is_action_pressed("pause"):
		_on_close_settings()
		get_viewport().set_input_as_handled()
		return

	if map_overlay.visible:
		if event is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
			if absf(jm.axis_value) > 0.25 and not _using_gamepad:
				_on_input_mode_changed(true)
			# Swallow stick/trigger motion so Godot GUI focus never grabs Sidebar buttons while panning/zooming!
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton:
			var mjb: InputEventJoypadButton = event as InputEventJoypadButton
			if mjb.pressed:
				if not _using_gamepad:
					_on_input_mode_changed(true)
				match mjb.button_index:
					JOY_BUTTON_A:
						full_map_canvas.place_waypoint_at_cursor()
					JOY_BUTTON_X:
						full_map_canvas.clear_waypoint()
					JOY_BUTTON_Y:
						_on_center_hero()
						AudioManager.play_ui("select", -7.0)
					JOY_BUTTON_RIGHT_STICK:
						_on_reset_map_view()
						AudioManager.play_ui("select", -7.0)
					JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
						full_map_canvas.cycle_landmark(1)
						AudioManager.play_ui("cursor", -8.0)
					JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
						full_map_canvas.cycle_landmark(-1)
						AudioManager.play_ui("cursor", -8.0)
					JOY_BUTTON_DPAD_UP:
						_on_zoom_in()
						AudioManager.play_ui("cursor", -9.0)
					JOY_BUTTON_DPAD_DOWN:
						_on_zoom_out()
						AudioManager.play_ui("cursor", -9.0)
					JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
						_on_close_map_btn()
			# Swallow all joypad button press & release events while World Map is open!
			get_viewport().set_input_as_handled()
			return

	if not (event is InputEventJoypadButton):
		if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35:
			_ensure_overlay_focus()
		return
	var jb: InputEventJoypadButton = event as InputEventJoypadButton
	if not jb.pressed:
		return

	if pause_overlay.visible and settings_margin.visible:
		if jb.button_index == JOY_BUTTON_B or jb.button_index == JOY_BUTTON_START:
			_on_close_settings()
			get_viewport().set_input_as_handled()
			return
		_ensure_overlay_focus()
		return

	if loadout_overlay.visible:
		if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_select_loadout_slot((_selected_loadout_slot + 3) % 4)
			get_viewport().set_input_as_handled()
			return
		elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_select_loadout_slot((_selected_loadout_slot + 1) % 4)
			get_viewport().set_input_as_handled()
			return
		_ensure_overlay_focus()
		return

	if pause_overlay.visible or death_overlay.visible:
		_ensure_overlay_focus()


func _ensure_overlay_focus() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	if death_overlay.visible:
		respawn_btn.grab_focus()
	elif loadout_overlay.visible:
		pick_slot_0.grab_focus()
	elif pause_overlay.visible:
		if settings_margin.visible:
			render_dist_slider.grab_focus()
		else:
			resume_btn.grab_focus()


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
	if _using_gamepad:
		time_lbl.text = label + ("  [LT+↑: Torch]" if is_night else "  [LT+→: Time]")
	else:
		time_lbl.text = label + ("  [L: Light Torch]" if is_night else "  [N: Advance Time]")


func _on_torch_changed(enabled: bool) -> void:
	var tag: String = "[LT+↑]" if _using_gamepad else "[L]"
	torch_btn.text = ("Stow Torch " if enabled else "Light Torch ") + tag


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
	crosshair_dot.visible = not paused and not map_overlay.visible and not loadout_overlay.visible
	if paused:
		resume_btn.grab_focus()
	AudioManager.play_ui("popup_open" if paused else "popup_close", -6.0)


func _on_open_loadout_from_pause() -> void:
	if _player != null:
		_player.set_loadout_open(true)


func _on_loadout_toggled(open: bool) -> void:
	loadout_overlay.visible = open
	crosshair_dot.visible = not open and not pause_overlay.visible and not map_overlay.visible
	if open:
		_rebuild_loadout_lists("", _selected_loadout_slot)
	AudioManager.play_ui("popup_open" if open else "popup_close", -6.0)


func _on_close_loadout_btn() -> void:
	if _player != null:
		_player.set_loadout_open(false)


func _on_loadout_changed() -> void:
	_refresh_attuned_slots()


func _select_loadout_slot(slot_idx: int) -> void:
	_selected_loadout_slot = clampi(slot_idx, 0, 3)
	AudioManager.play_ui("select", -7.0)
	_rebuild_loadout_lists("", _selected_loadout_slot)
	var sid: String = GameManager.get_equipped_skill_id(_selected_loadout_slot)
	_show_skill_description(sid)


func _show_skill_description(sid: String) -> void:
	var sdata: Dictionary = GameManager.get_skill_data(sid)
	if sdata.is_empty():
		return
	var cost_tag: String = "%d ST" % int(sdata.get("cost", 0)) if str(sdata.get("cost_type", "mana")) == "stamina" else "%d MP" % int(sdata.get("cost", 0))
	var req_tag: String = "Melee Weapon" if bool(sdata.get("requires_melee", false)) else ("Off-Hand Spellbook" if bool(sdata.get("requires_book", false)) else "Any Weapon")
	skill_desc_lbl.text = "%s  (%s  |  %.1fs CD  |  %s)\n%s" % [
		str(sdata.get("name", sid)),
		cost_tag,
		float(sdata.get("cooldown", 6.0)),
		req_tag,
		str(sdata.get("description", "")),
	]


func _rebuild_loadout_lists(focus_skill_id: String = "", focus_slot: int = -1) -> void:
	var slot_btns: Array[Button] = [pick_slot_0, pick_slot_1, pick_slot_2, pick_slot_3]
	var kb_tags: PackedStringArray = ["[1]", "[2]", "[3]", "[4]"]
	var pad_tags: PackedStringArray = ["LT+X", "LT+Y", "LT+B", "LT+A"]
	for i in 4:
		var sid: String = GameManager.get_equipped_skill_id(i)
		var sdata: Dictionary = GameManager.get_skill_data(sid)
		var tag: String = pad_tags[i] if _using_gamepad else kb_tags[i]
		var marker: String = " ◀" if i == _selected_loadout_slot else ""
		slot_btns[i].text = "%s %s%s" % [tag, str(sdata.get("short_name", "Empty")), marker]
		slot_btns[i].modulate = Color(1.25, 1.15, 0.78, 1.0) if i == _selected_loadout_slot else Color(0.88, 0.88, 0.90, 1.0)

	for child in combat_skill_list.get_children():
		child.queue_free()
	for child in spell_skill_list.get_children():
		child.queue_free()

	var focus_target: Control = null
	for sid in GameManager.COMBAT_SKILL_ORDER:
		var sdata: Dictionary = GameManager.get_skill_data(sid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		var cost_s: String = "%dS" % int(sdata.get("cost", 0)) if str(sdata.get("cost_type", "mana")) == "stamina" else "%dM" % int(sdata.get("cost", 0))
		var badge: String = ""
		if GameManager.get_equipped_skill_id(0) == sid:
			badge = "  [SLOT 1]"
		elif GameManager.get_equipped_skill_id(1) == sid:
			badge = "  [SLOT 2]"
		btn.text = "%s (%s, %.0fs)%s" % [str(sdata.get("name", sid)), cost_s, float(sdata.get("cooldown", 6.0)), badge]
		if not badge.is_empty():
			btn.modulate = Color(1.18, 1.06, 0.72, 1.0)
		btn.pressed.connect(func(): _on_pick_combat_skill(sid))
		btn.mouse_entered.connect(func(): _show_skill_description(sid))
		btn.focus_entered.connect(func(): _show_skill_description(sid))
		combat_skill_list.add_child(btn)
		if sid == focus_skill_id:
			focus_target = btn

	for sid in GameManager.SPELL_SKILL_ORDER:
		var sdata: Dictionary = GameManager.get_skill_data(sid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		var cost_s: String = "%dM" % int(sdata.get("cost", 0))
		var badge: String = ""
		if GameManager.get_equipped_skill_id(2) == sid:
			badge = "  [SLOT 3]"
		elif GameManager.get_equipped_skill_id(3) == sid:
			badge = "  [SLOT 4]"
		btn.text = "%s (%s, %.0fs)%s" % [str(sdata.get("name", sid)), cost_s, float(sdata.get("cooldown", 10.0)), badge]
		if not badge.is_empty():
			btn.modulate = Color(0.95, 0.85, 1.20, 1.0)
		btn.pressed.connect(func(): _on_pick_spell_skill(sid))
		btn.mouse_entered.connect(func(): _show_skill_description(sid))
		btn.focus_entered.connect(func(): _show_skill_description(sid))
		spell_skill_list.add_child(btn)
		if sid == focus_skill_id:
			focus_target = btn

	UIThemeFactory.bind_button_sfx(loadout_panel)
	_show_skill_description(GameManager.get_equipped_skill_id(_selected_loadout_slot))
	if loadout_overlay.visible:
		if focus_target != null:
			focus_target.call_deferred("grab_focus")
		elif focus_slot >= 0 and focus_slot < slot_btns.size():
			slot_btns[focus_slot].call_deferred("grab_focus")


func _on_pick_combat_skill(sid: String) -> void:
	var target_slot: int = _selected_loadout_slot if _selected_loadout_slot <= 1 else 0
	_selected_loadout_slot = target_slot
	GameManager.set_combat_skill(target_slot, sid)
	AudioManager.play_ui("select", -5.0)
	_rebuild_loadout_lists(sid, -1)


func _on_pick_spell_skill(sid: String) -> void:
	var target_slot: int = (_selected_loadout_slot - 2) if _selected_loadout_slot >= 2 else 0
	_selected_loadout_slot = target_slot + 2
	GameManager.set_spell_skill(target_slot, sid)
	AudioManager.play_ui("select", -5.0)
	_rebuild_loadout_lists(sid, -1)


func _on_open_settings() -> void:
	_sync_settings_ui()
	pause_center.visible = false
	settings_margin.visible = true
	# Keep overlay super light while in Settings so you see live Bloom & Fog changes in the world!
	pause_overlay.color = Color(0.03, 0.04, 0.06, 0.14)
	render_dist_slider.grab_focus()
	AudioManager.play_ui("popup_open", -6.0)


func _on_close_settings() -> void:
	SaveManager.save_settings()
	settings_margin.visible = false
	pause_center.visible = true
	pause_overlay.color = Color(0.03, 0.04, 0.06, 0.65)
	settings_btn.grab_focus()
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
	if is_open and _is_tutorial_mode:
		if _player != null:
			_player.set_map_open(false)
		GameManager.notify("World Map unlocks once you step through the North Gate into Ashenvale!")
		return
	map_overlay.visible = is_open
	crosshair_dot.visible = not is_open and not pause_overlay.visible and not loadout_overlay.visible
	AudioManager.play_ui("popup_open" if is_open else "popup_close", -6.0)
	if is_open and _player != null:
		full_map_canvas.update_player(_player.global_position, _player.get_facing_yaw(), _player.get_camera_yaw())
		if _using_gamepad or not Input.get_connected_joypads().is_empty():
			# Release focus from Sidebar buttons so Left Stick, D-Pad & A/X/Y/B drive the Map directly!
			get_viewport().gui_release_focus()
			full_map_canvas.activate_gamepad_cursor(true)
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
	var wid: String = str(w.get("id", GameManager.equipped_weapon_id))
	var wname: String = GameManager.get_weapon_display_name(wid)
	var dmg: int = GameManager.get_weapon_effective_damage(wid)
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
	_last_has_melee = is_melee
	_on_offhand_changed(GameManager.equipped_offhand_id)


func _on_offhand_changed(off_id: String) -> void:
	var has_book: bool = false
	var off_key: String = "[D-Pad ←]" if _using_gamepad else "[C]"
	if off_id.is_empty() or not GameManager.SHIELD_CATALOG.has(off_id):
		offhand_lbl.text = "Off-Hand: None %s" % off_key
		offhand_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.95))
		slot_block_lbl.text = "Guard"
	else:
		var sdata: Dictionary = GameManager.SHIELD_CATALOG[off_id] as Dictionary
		var kind: String = str(sdata.get("kind", "shield"))
		has_book = (kind == "book")
		if has_book:
			offhand_lbl.text = "%s %s" % [str(sdata.get("name", "Grimoire")), "[LT+B/A]" if _using_gamepad else "[3-4]"]
			offhand_lbl.add_theme_color_override("font_color", Color(0.86, 0.68, 1.0, 1.0))
			slot_block_lbl.text = "Guard"
		else:
			offhand_lbl.text = "%s %s" % [str(sdata.get("name", "Shield")), off_key]
			offhand_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.95))
			slot_block_lbl.text = "Shield" if kind == "shield" else "Guard"
	_last_has_book = has_book
	_refresh_attuned_slots()


func _on_gold_changed(_new_gold: int) -> void:
	_refresh_gold_and_weight()


func _refresh_gold_and_weight() -> void:
	var wt: float = GameManager.get_carry_weight()
	var wt_max: float = GameManager.get_max_carry_weight()
	var tier: String = GameManager.get_encumbrance_tier()
	gold_lbl.text = "%dg  |  %.1f/%.0fkg" % [GameManager.gold, wt, wt_max]
	if tier == "Overencumbered":
		gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32))
	elif tier == "Heavy":
		gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
	else:
		gold_lbl.add_theme_color_override("font_color", Color(0.99, 0.86, 0.42))


func _on_potion_changed(new_count: int) -> void:
	_on_flask_changed(new_count, GameManager.max_potions)


func _on_flask_changed(charges: int, max_charges: int) -> void:
	slot_pot_lbl.text = "Flask %d/%d" % [charges, max_charges]
	slot_pot.modulate = Color(1.0, 1.0, 1.0, 1.0) if charges > 0 else Color(0.55, 0.52, 0.55, 0.72)


func _on_level_up(_new_level: int) -> void:
	_refresh_hero_header()
	_refresh_bars()


func _on_interact_prompt_changed(prompt: String) -> void:
	interact_panel.visible = not prompt.is_empty()
	interact_lbl.text = prompt


func _on_input_mode_changed(using_pad: bool) -> void:
	_using_gamepad = using_pad
	if _rpg_modals != null:
		_rpg_modals.set_using_gamepad(using_pad)
	_refresh_input_glyphs()
	_on_offhand_changed(GameManager.equipped_offhand_id)
	if loadout_overlay.visible:
		_rebuild_loadout_lists()


func _on_skill_modifier_changed(lt_held: bool) -> void:
	_lt_active = lt_held
	_refresh_attuned_slots()


func _refresh_input_glyphs() -> void:
	if _using_gamepad:
		slot_lmb_key.text = "X / RB"
		slot_rmb_key.text = "Y / RT"
		slot_block_key.text = "LB"
		slot_parry_key.text = "LB Tap"
		slot_pot_key.text = "D-Pad ↑"
		weapon_swap_tag.text = "[D-Pad →]"
		loadout_btn.text = "Skill Loadout [D-Pad ↓]"
		if _inv_pause_btn != null:
			_inv_pause_btn.text = "Inventory & Gear [LT+Back]"
		close_loadout_btn.text = "Close [B]"
		close_map_btn.text = "Close [B]"
		center_hero_btn.text = "Center on Hero [Y]"
		clear_wp_btn.text = "Clear Waypoint [X]"
		reset_view_btn.text = "Show Full World [R3]"
		map_hint_lbl.text = "LS: Cursor  |  RS / LT-RT: Zoom  |  A: Waypoint  |  X: Clear  |  D-Pad: Landmarks  |  B: Close"
		time_btn.text = "Advance Time [LT+→]"
		controls_lbl.text = "LS/RS: Move/Cam | L3: Sprint | B: Roll | R3: Lock | LT+Back: Bag\nX/RB: Light | Y/RT: Heavy | LB: Guard/Parry | LT+XYBA: Skills | D-Pad ↑: Flask"
	else:
		slot_lmb_key.text = "LMB"
		slot_rmb_key.text = "RMB"
		slot_block_key.text = "[V]"
		slot_parry_key.text = "[B]"
		slot_pot_key.text = "[F]"
		weapon_swap_tag.text = "[Tab]"
		loadout_btn.text = "Skill Loadout [K]"
		if _inv_pause_btn != null:
			_inv_pause_btn.text = "Inventory & Gear [I]"
		close_loadout_btn.text = "Close [K]"
		close_map_btn.text = "Close [M]"
		center_hero_btn.text = "Center on Hero"
		clear_wp_btn.text = "Clear Waypoint"
		reset_view_btn.text = "Show Full World"
		map_hint_lbl.text = "Drag: Pan  |  Scroll: Zoom  |  Left-Click: Waypoint  |  Right-Click: Clear"
		time_btn.text = "Advance Time [N]"
		controls_lbl.text = "WASD: Move | Q: Roll | G/MMB: Lock | E: Use | I: Bag | K: Loadout\nLMB/RMB: Atk | V: Guard | B: Parry | 1-4: Skills | F: Flask"
	if _player != null:
		_on_torch_changed(_player.is_torch_enabled())
	_refresh_attuned_slots()


func _on_attuned_skills_updated(cds: PackedFloat32Array, has_melee: bool, has_book: bool, aegis_active: bool, haste_active: bool, is_blocking: bool) -> void:
	_last_attuned_cds = cds
	_last_has_melee = has_melee
	_last_has_book = has_book
	_last_aegis_active = aegis_active
	_last_haste_active = haste_active
	slot_block.modulate = Color(1.18, 1.12, 0.85, 1.0) if is_blocking else Color.WHITE
	_refresh_attuned_slots()


func _refresh_attuned_slots() -> void:
	var panels: Array[PanelContainer] = [slot_a0, slot_a1, slot_a2, slot_a3]
	var keys: Array[Label] = [slot_a0_key, slot_a1_key, slot_a2_key, slot_a3_key]
	var lbls: Array[Label] = [slot_a0_lbl, slot_a1_lbl, slot_a2_lbl, slot_a3_lbl]
	var kb_tags: PackedStringArray = ["[1]", "[2]", "[3]", "[4]"]
	var pad_tags: PackedStringArray = ["LT+X", "LT+Y", "LT+B", "LT+A"]
	var lt_tags: PackedStringArray = ["[X]", "[Y]", "[B]", "[A]"]

	for i in 4:
		var sid: String = GameManager.get_equipped_skill_id(i)
		var sdata: Dictionary = GameManager.get_skill_data(sid)
		var is_spell: bool = (i >= 2)
		var cd_val: float = _last_attuned_cds[i] if i < _last_attuned_cds.size() else 0.0
		var need_melee: bool = bool(sdata.get("requires_melee", false))
		var need_book: bool = bool(sdata.get("requires_book", false))
		var usable: bool = (not need_melee or _last_has_melee) and (not need_book or _last_has_book or GameManager.has_book_equipped())

		var cost_unit: String = "S" if str(sdata.get("cost_type", "mana")) == "stamina" else "M"
		var cost_num: int = int(sdata.get("cost", 0))
		var k_prefix: String = (lt_tags[i] if _lt_active else pad_tags[i]) if _using_gamepad else kb_tags[i]
		keys[i].text = "%s %d%s" % [k_prefix, cost_num, cost_unit]
		var col: Color = sdata.get("color", Color(0.95, 0.88, 0.62)) as Color
		keys[i].add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if _lt_active else col)

		if is_spell:
			panels[i].add_theme_stylebox_override("panel", _spell_slot_lt_style if _lt_active else _spell_slot_style)
		else:
			panels[i].add_theme_stylebox_override("panel", _combat_slot_lt_style if _lt_active else _combat_slot_style)

		var buff_lit: bool = (sid == "aegis_blessing" and _last_aegis_active) or (sid == "windstep_haste" and _last_haste_active)
		if cd_val > 0.05:
			lbls[i].text = "%.1fs" % cd_val
			panels[i].modulate = Color(1.16, 1.08, 0.74, 1.0) if buff_lit else Color(0.58, 0.56, 0.60, 0.80)
		elif not usable:
			lbls[i].text = str(sdata.get("short_name", "Skill"))
			panels[i].modulate = Color(0.45, 0.45, 0.50, 0.62)
		else:
			lbls[i].text = str(sdata.get("short_name", "Skill"))
			if buff_lit:
				panels[i].modulate = Color(1.24, 1.15, 0.78, 1.0)
			elif _lt_active:
				panels[i].modulate = Color(1.18, 1.16, 1.05, 1.0)
			else:
				panels[i].modulate = Color.WHITE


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
	if _rpg_modals != null and _rpg_modals.is_modal_open():
		_rpg_modals.close_modal()
	boss_bar_panel.visible = false
	pause_overlay.visible = false
	map_overlay.visible = false
	loadout_overlay.visible = false
	crosshair_dot.visible = false
	death_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	respawn_btn.grab_focus()


func _on_respawn_pressed() -> void:
	AudioManager.play_ui("select", -5.0)
	death_overlay.visible = false
	crosshair_dot.visible = true
	if _world != null and _world.has_method("respawn_player_at_outpost"):
		_world.call("respawn_player_at_outpost")
