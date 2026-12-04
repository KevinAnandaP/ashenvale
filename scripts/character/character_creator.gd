extends Control
## Full 3D Character Creator Screen for Ashenvale ARPG.
## Allows customizing Name, Body Type, Skin Tone, Hairstyle, Hair Color, Beard,
## Modular Outfit + Variant + Hood/Pauldrons, and Starter Class (with live KayKit weapons
## & interactive AnimationTree preview buttons), then saves and launches into the world.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const TUTORIAL_WORLD_SCENE := "res://scenes/world/tutorial_world.tscn"
const GAME_WORLD_SCENE := "res://scenes/world/open_world.tscn"
const CLASS_IDS: Array[String] = ["vanguard", "ranger", "arcanist", "warden"]

@onready var stage_viewport: SubViewportContainer = $StageViewport
@onready var stage: Node3D = $StageViewport/SubViewport/CharacterCreatorStage
@onready var drag_hint_lbl: Label = $Margin/DragHint

@onready var name_edit: LineEdit = $Margin/MainSplit/LeftPanel/Box/NameRow/NameEdit
@onready var body_btn: Button = $Margin/MainSplit/LeftPanel/Box/BodyRow/BodyBtn
@onready var skin_btn: Button = $Margin/MainSplit/LeftPanel/Box/SkinRow/SkinBtn
@onready var hair_btn: Button = $Margin/MainSplit/LeftPanel/Box/HairRow/HairBtn
@onready var hair_color_btn: Button = $Margin/MainSplit/LeftPanel/Box/HairColorRow/HairColorBtn
@onready var beard_btn: Button = $Margin/MainSplit/LeftPanel/Box/BeardRow/BeardBtn
@onready var outfit_btn: Button = $Margin/MainSplit/LeftPanel/Box/OutfitRow/OutfitBtn
@onready var variant_btn: Button = $Margin/MainSplit/LeftPanel/Box/VariantRow/VariantBtn
@onready var hood_btn: Button = $Margin/MainSplit/LeftPanel/Box/AccRow/HoodBtn
@onready var pauldron_btn: Button = $Margin/MainSplit/LeftPanel/Box/AccRow/PauldronBtn

@onready var class_btn: Button = $Margin/MainSplit/RightPanel/Box/ClassBtn
@onready var class_desc: Label = $Margin/MainSplit/RightPanel/Box/ClassDesc
@onready var stats_label: Label = $Margin/MainSplit/RightPanel/Box/StatsLabel
@onready var loadout_label: Label = $Margin/MainSplit/RightPanel/Box/LoadoutLabel
@onready var closeup_btn: Button = $Margin/MainSplit/RightPanel/Box/CameraBtn
@onready var randomize_btn: Button = $Margin/MainSplit/RightPanel/Box/RandomizeBtn

@onready var anim_idle_btn: Button = $Margin/BottomArea/AnimBar/IdleBtn
@onready var anim_walk_btn: Button = $Margin/BottomArea/AnimBar/WalkBtn
@onready var anim_sprint_btn: Button = $Margin/BottomArea/AnimBar/SprintBtn
@onready var anim_attack_btn: Button = $Margin/BottomArea/AnimBar/AttackBtn
@onready var anim_heavy_btn: Button = $Margin/BottomArea/AnimBar/HeavyBtn
@onready var anim_roll_btn: Button = $Margin/BottomArea/AnimBar/RollBtn
@onready var anim_block_btn: Button = $Margin/BottomArea/AnimBar/BlockBtn
@onready var anim_cast_btn: Button = $Margin/BottomArea/AnimBar/CastBtn

@onready var back_btn: Button = $Margin/BottomArea/ActionBar/BackBtn
@onready var start_btn: Button = $Margin/BottomArea/ActionBar/StartBtn

var _profile: Dictionary = {}
var _hair_idx: int = 0
var _hair_color_idx: int = 0
var _class_idx: int = 0
var _is_dragging: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UIThemeFactory.get_theme()
	_profile = GameManager.hero_profile.duplicate(true)
	_sync_indices_from_profile()

	name_edit.text = str(_profile.get("name", "Aric"))
	name_edit.text_changed.connect(_on_name_changed)

	body_btn.pressed.connect(_on_toggle_body)
	skin_btn.pressed.connect(_on_toggle_skin)
	hair_btn.pressed.connect(_on_cycle_hair)
	hair_color_btn.pressed.connect(_on_cycle_hair_color)
	beard_btn.pressed.connect(_on_toggle_beard)
	outfit_btn.pressed.connect(_on_toggle_outfit)
	variant_btn.pressed.connect(_on_toggle_variant)
	hood_btn.pressed.connect(_on_toggle_hood)
	pauldron_btn.pressed.connect(_on_toggle_pauldrons)

	class_btn.pressed.connect(_on_cycle_class)
	closeup_btn.pressed.connect(_on_toggle_closeup)
	randomize_btn.pressed.connect(_on_randomize)

	anim_idle_btn.pressed.connect(func() -> void: stage.call("preview_locomotion", 0.0))
	anim_walk_btn.pressed.connect(func() -> void: stage.call("preview_locomotion", 0.35))
	anim_sprint_btn.pressed.connect(func() -> void: stage.call("preview_locomotion", 1.0))
	anim_attack_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sword_swing")
		stage.call("preview_action", "Attack_A")
	)
	anim_heavy_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("heavy_swing")
		stage.call("preview_action", "Attack_Heavy")
	)
	anim_roll_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("dodge")
		stage.call("preview_action", "Roll")
	)
	anim_block_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("block")
		stage.call("preview_action", "Block")
	)
	anim_cast_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("spell_cast")
		stage.call("preview_action", "Cast")
	)

	back_btn.pressed.connect(_on_back)
	start_btn.pressed.connect(_on_begin_adventure)

	UIThemeFactory.bind_button_sfx(self)
	_refresh_all()
	body_btn.grab_focus()
	if not Input.get_connected_joypads().is_empty():
		_set_pad_hint(true)


func _set_pad_hint(using_pad: bool) -> void:
	if drag_hint_lbl == null:
		return
	if using_pad:
		drag_hint_lbl.text = "\n\nRS: Rotate  |  LB/RB: Class  |  Y: Random  |  X: Swing  |  R3: Zoom  |  Start: Begin  |  B: Back"
	else:
		drag_hint_lbl.text = "\n\nDrag hero to rotate 360°"


func _process(delta: float) -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		var rx: float = Input.get_joy_axis(pads[0], JOY_AXIS_RIGHT_X)
		if absf(rx) > 0.18:
			_set_pad_hint(true)
			stage.call("rotate_hero", rx * 2.8 * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		_set_pad_hint(true)
		if not jb.pressed:
			return
		if get_viewport().gui_get_focus_owner() == null:
			body_btn.grab_focus()
		match jb.button_index:
			JOY_BUTTON_START:
				_on_begin_adventure()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_B:
				if name_edit.has_focus():
					body_btn.grab_focus()
				else:
					_on_back()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_Y:
				_on_randomize()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_X:
				AudioManager.play_sfx("sword_swing")
				stage.call("preview_action", "Attack_A")
				get_viewport().set_input_as_handled()
			JOY_BUTTON_LEFT_SHOULDER:
				_class_idx = (_class_idx - 1 + CLASS_IDS.size()) % CLASS_IDS.size()
				var cid: String = CLASS_IDS[_class_idx]
				_profile["hero_class"] = cid
				var cls: Dictionary = GameManager.CLASS_CATALOG[cid] as Dictionary
				_profile["outfit"] = str(cls["starter_outfit"])
				AudioManager.play_ui("select", -6.0)
				_refresh_all()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_RIGHT_SHOULDER:
				AudioManager.play_ui("select", -6.0)
				_on_cycle_class()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_RIGHT_STICK:
				AudioManager.play_ui("select", -6.0)
				_on_toggle_closeup()
				get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35:
		_set_pad_hint(true)
		if get_viewport().gui_get_focus_owner() == null:
			body_btn.grab_focus()
	elif event is InputEventKey or event is InputEventMouseButton:
		_set_pad_hint(false)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_B and name_edit.has_focus():
			body_btn.grab_focus()
			AudioManager.play_ui("cancel", -7.0)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _is_over_center_stage(mb.position):
				_is_dragging = true
			elif not mb.pressed:
				_is_dragging = false
	elif event is InputEventMouseMotion and _is_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		stage.call("rotate_hero", mm.relative.x * 0.012)


func _is_over_center_stage(pos: Vector2) -> bool:
	var vw: float = get_viewport_rect().size.x
	var vh: float = get_viewport_rect().size.y
	return pos.x > vw * 0.28 and pos.x < vw * 0.72 and pos.y < vh * 0.80


func _sync_indices_from_profile() -> void:
	var h_id: String = str(_profile.get("hairstyle", "Hair_SimpleParted"))
	for i in ModularCharacterRig.HAIRSTYLE_OPTIONS.size():
		if str(ModularCharacterRig.HAIRSTYLE_OPTIONS[i]["id"]) == h_id:
			_hair_idx = i
			break

	var hc: String = str(_profile.get("hair_color", "#4a3321"))
	for i in ModularCharacterRig.HAIR_COLORS.size():
		if str(ModularCharacterRig.HAIR_COLORS[i]["hex"]) == hc:
			_hair_color_idx = i
			break

	var cid: String = str(_profile.get("hero_class", "vanguard"))
	var found: int = CLASS_IDS.find(cid)
	_class_idx = found if found != -1 else 0


func _refresh_all() -> void:
	var is_female: bool = str(_profile.get("body_type", "male")) == "female"
	var skin: String = str(_profile.get("skin_tone", "light"))
	var outfit: String = str(_profile.get("outfit", "ranger"))
	var variant: int = int(_profile.get("outfit_variant", 1))
	var show_hood: bool = bool(_profile.get("show_hood", false))
	var show_pauldrons: bool = bool(_profile.get("show_pauldrons", true))
	var has_beard: bool = bool(_profile.get("has_beard", false))

	var hair_opt: Dictionary = ModularCharacterRig.HAIRSTYLE_OPTIONS[_hair_idx]
	var color_opt: Dictionary = ModularCharacterRig.HAIR_COLORS[_hair_color_idx]

	body_btn.text = "Female" if is_female else "Male"
	skin_btn.text = "Light" if skin == "light" else "Dark"
	hair_btn.text = str(hair_opt["label"])
	hair_color_btn.text = str(color_opt["name"])

	beard_btn.disabled = is_female
	beard_btn.text = "N/A" if is_female else ("Beard: On" if has_beard else "Beard: Off")

	outfit_btn.text = "Ranger" if outfit == "ranger" else "Peasant"
	variant_btn.text = "Palette %d" % variant

	var is_ranger: bool = outfit == "ranger"
	hood_btn.disabled = not is_ranger
	pauldron_btn.disabled = not is_ranger
	hood_btn.text = "Hood: On" if (is_ranger and show_hood) else "Hood: Off"
	pauldron_btn.text = "Pauldrons: On" if (is_ranger and show_pauldrons) else "Pauldrons: Off"

	# Class info & starter gear
	var class_id: String = CLASS_IDS[_class_idx]
	var cls: Dictionary = GameManager.CLASS_CATALOG[class_id] as Dictionary
	class_btn.text = "< %s >" % str(cls["name"])
	class_desc.text = str(cls["description"])
	stats_label.text = "HP: %d   |   Stamina: %d   |   Mana: %d" % [
		int(cls["base_hp"]),
		int(cls["base_stamina"]),
		int(cls["base_mana"]),
	]

	var w_id: String = str(cls["starter_weapon"])
	var off_id: String = str(cls["starter_offhand"])
	var w_name: String = str((GameManager.WEAPON_CATALOG[w_id] as Dictionary)["name"])
	var off_text: String = ""
	if not off_id.is_empty() and GameManager.SHIELD_CATALOG.has(off_id):
		off_text = " + " + str((GameManager.SHIELD_CATALOG[off_id] as Dictionary)["name"])
	loadout_label.text = "Gear: %s%s" % [w_name, off_text]

	stage.call("update_hero", _profile, w_id, off_id)


func _on_name_changed(new_text: String) -> void:
	_profile["name"] = new_text.strip_edges()


func _on_toggle_body() -> void:
	var now_female: bool = str(_profile.get("body_type", "male")) != "female"
	_profile["body_type"] = "female" if now_female else "male"
	if now_female:
		_profile["has_beard"] = false
	_refresh_all()


func _on_toggle_skin() -> void:
	_profile["skin_tone"] = "dark" if str(_profile.get("skin_tone", "light")) == "light" else "light"
	_refresh_all()


func _on_cycle_hair() -> void:
	_hair_idx = (_hair_idx + 1) % ModularCharacterRig.HAIRSTYLE_OPTIONS.size()
	_profile["hairstyle"] = str(ModularCharacterRig.HAIRSTYLE_OPTIONS[_hair_idx]["id"])
	_refresh_all()


func _on_cycle_hair_color() -> void:
	_hair_color_idx = (_hair_color_idx + 1) % ModularCharacterRig.HAIR_COLORS.size()
	_profile["hair_color"] = str(ModularCharacterRig.HAIR_COLORS[_hair_color_idx]["hex"])
	_refresh_all()


func _on_toggle_beard() -> void:
	_profile["has_beard"] = not bool(_profile.get("has_beard", false))
	_refresh_all()


func _on_toggle_outfit() -> void:
	_profile["outfit"] = "peasant" if str(_profile.get("outfit", "ranger")) == "ranger" else "ranger"
	_refresh_all()


func _on_toggle_variant() -> void:
	_profile["outfit_variant"] = 2 if int(_profile.get("outfit_variant", 1)) == 1 else 1
	_refresh_all()


func _on_toggle_hood() -> void:
	_profile["show_hood"] = not bool(_profile.get("show_hood", false))
	_refresh_all()


func _on_toggle_pauldrons() -> void:
	_profile["show_pauldrons"] = not bool(_profile.get("show_pauldrons", true))
	_refresh_all()


func _on_cycle_class() -> void:
	_class_idx = (_class_idx + 1) % CLASS_IDS.size()
	var cid: String = CLASS_IDS[_class_idx]
	_profile["hero_class"] = cid
	var cls: Dictionary = GameManager.CLASS_CATALOG[cid] as Dictionary
	_profile["outfit"] = str(cls["starter_outfit"])
	_refresh_all()


func _on_toggle_closeup() -> void:
	var close: bool = bool(stage.call("toggle_closeup"))
	closeup_btn.text = "Full Body View" if close else "Face Close-Up"


func _on_randomize() -> void:
	var names_m: Array[String] = ["Aric", "Rowan", "Garrick", "Caelum", "Bram", "Theron"]
	var names_f: Array[String] = ["Lyra", "Sylvi", "Freya", "Elara", "Mira", "Nyx"]
	var is_f: bool = randf() < 0.5
	_profile["body_type"] = "female" if is_f else "male"
	_profile["name"] = names_f[randi() % names_f.size()] if is_f else names_m[randi() % names_m.size()]
	name_edit.text = str(_profile["name"])
	_profile["skin_tone"] = "light" if randf() < 0.5 else "dark"
	_hair_idx = randi() % ModularCharacterRig.HAIRSTYLE_OPTIONS.size()
	_profile["hairstyle"] = str(ModularCharacterRig.HAIRSTYLE_OPTIONS[_hair_idx]["id"])
	_hair_color_idx = randi() % ModularCharacterRig.HAIR_COLORS.size()
	_profile["hair_color"] = str(ModularCharacterRig.HAIR_COLORS[_hair_color_idx]["hex"])
	_profile["has_beard"] = (not is_f) and (randf() < 0.45)
	_profile["outfit"] = "ranger" if randf() < 0.6 else "peasant"
	_profile["outfit_variant"] = 1 if randf() < 0.5 else 2
	_profile["show_hood"] = randf() < 0.35
	_profile["show_pauldrons"] = randf() < 0.7
	_class_idx = randi() % CLASS_IDS.size()
	_profile["hero_class"] = CLASS_IDS[_class_idx]
	AudioManager.play_ui("swipe")
	_refresh_all()


func _on_back() -> void:
	SceneTransition.change_scene(MAIN_MENU_SCENE, 0.5)


func _on_begin_adventure() -> void:
	if str(_profile.get("name", "")).strip_edges().is_empty():
		_profile["name"] = "Wanderer"
	GameManager.apply_new_hero_profile(_profile)
	SaveManager.save_game()
	AudioManager.play_sfx("level_up", -5.0)
	SceneTransition.change_scene(TUTORIAL_WORLD_SCENE, 0.55)
