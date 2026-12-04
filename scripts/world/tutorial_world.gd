extends Node3D
## Flat-World Combat, Parry & Inventory Training Grounds before entering the main Open World.
## Gives new players a cozy, perfectly level stylized courtyard to practice:
## 1) Movement, L3 Toggle Sprint & Dodge Roll
## 2) Light & Heavy Weapon Combos (Training Dummy)
## 3) Active Parry & Guard Break (Non-lethal Sparring Puglin)
## 4) Attuned Skills & Crimson Flask / Bonfire Rest
## 5) Inventory, Carry Weight & Dropping / Picking Up 3D Items (10-min timer)
## Players can complete all 5 for a graduate bonus (+100g, +100 XP) or step through the North Gate anytime!

signal biome_changed(biome_name: String, biome_subtitle: String)
signal time_of_day_updated(label: String, is_night: bool)

const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var landmarks_root: Node3D = $Landmarks
@onready var player: PlayerController = $Player
@onready var hud: CanvasLayer = $ExplorationHUD

var _sky_mat: ShaderMaterial = null
var _gate: TutorialGate = null
var _sparring_enemy: EnemyBase = null
var _sparring_respawn_timer: float = -1.0
var _using_gamepad: bool = false
var _graduated: bool = false

# 5-Step Guided Tutorial Progress
var _flags: Dictionary = {
	"move": false, "sprint": false, "dodge": false,
	"light_attack": false, "heavy_attack": false,
	"parry": false, "guard_break": false,
	"skill_cast": false, "flask_or_rest": false,
	"inventory_opened": false, "item_dropped": false, "item_picked_up": false,
}

var _tut_layer: CanvasLayer = null
var _tut_panel: PanelContainer = null
var _step_labels: Array[Label] = []
var _progress_lbl: Label = null


func _ready() -> void:
	add_to_group("open_world")
	add_to_group("tutorial_world")

	_sky_mat = SkyController.apply_to_environment(world_env, 0.60)
	_apply_daylight()
	_build_flat_arena()
	_build_scenic_perimeter()
	_spawn_training_stations()
	_build_tutorial_tracker_ui()

	# Place hero at the southern entry facing North toward all training stations & the Departure Gate!
	player.global_position = Vector3(0.0, 0.25, 11.5)
	player.restore_saved_orientation(0.0, 0.0, false, false)

	if hud != null:
		hud.call("bind_world", self, player)
		if hud.has_method("set_tutorial_mode"):
			hud.call("set_tutorial_mode", true)

	player.input_mode_changed.connect(_on_input_mode_changed)
	_using_gamepad = player.is_using_gamepad() or not Input.get_connected_joypads().is_empty()
	GameManager.tutorial_event.connect(_on_tutorial_event)

	biome_changed.emit("Training Grounds", "Practice Combat, Parry & Carry Weight before entering Ashenvale")
	time_of_day_updated.emit("Morning Training", false)
	_refresh_tutorial_ui()


func _apply_daylight() -> void:
	if _sky_mat != null:
		SkyController.update_sky(_sky_mat, 0.34, sun, world_env.environment)


func _build_flat_arena() -> void:
	# Perfectly level 86m x 86m emerald meadow ground plane at exact y = 0.0
	var ground_body := StaticBody3D.new()
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(92.0, 1.0, 92.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(col)
	landmarks_root.add_child(ground_body)

	var meadow := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(92.0, 92.0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.28, 0.52, 0.24)
	grass_mat.roughness = 0.94
	pl.material = grass_mat
	meadow.mesh = pl
	landmarks_root.add_child(meadow)

	# Central flat sandstone sparring circle (radius 15m, subtle 0.02m height for zero z-fighting)
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 15.5
	cyl.bottom_radius = 15.8
	cyl.height = 0.04
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.56, 0.52, 0.42)
	stone_mat.roughness = 0.92
	cyl.material = stone_mat
	ring.mesh = cyl
	ring.position = Vector3(0.0, 0.01, -1.0)
	landmarks_root.add_child(ring)

	# Straight North-South cobblestone path leading from spawn to the Departure Gate
	var path_mesh := MeshInstance3D.new()
	var path_box := BoxMesh.new()
	path_box.size = Vector3(4.2, 0.04, 38.0)
	var path_mat := StandardMaterial3D.new()
	path_mat.albedo_color = Color(0.49, 0.46, 0.39)
	path_mat.roughness = 0.92
	path_box.material = path_mat
	path_mesh.mesh = path_box
	path_mesh.position = Vector3(0.0, 0.015, -5.0)
	landmarks_root.add_child(path_mesh)

	# Invisible boundary walls at +-32m so the player stays inside the flat arena
	var wall_defs: Array[Array] = [
		[Vector3(0.0, 4.0, -31.0), Vector3(66.0, 8.0, 1.5)],
		[Vector3(0.0, 4.0, 26.0), Vector3(66.0, 8.0, 1.5)],
		[Vector3(-31.0, 4.0, -2.5), Vector3(1.5, 8.0, 60.0)],
		[Vector3(31.0, 4.0, -2.5), Vector3(1.5, 8.0, 60.0)],
	]
	for wd in wall_defs:
		var wb := StaticBody3D.new()
		wb.collision_layer = 1
		wb.collision_mask = 0
		var wc := CollisionShape3D.new()
		var wb_sh := BoxShape3D.new()
		wb_sh.size = wd[1] as Vector3
		wc.shape = wb_sh
		wb.position = wd[0] as Vector3
		wb.add_child(wc)
		landmarks_root.add_child(wb)


func _build_scenic_perimeter() -> void:
	# Cozy medieval wooden fences around the courtyard edge
	var fence_path := "res://assets/models/village/Prop_WoodenFence_Extension1.gltf"
	for x in range(-22, 24, 4):
		if abs(x) > 4:
			_place_prop(fence_path, Vector3(float(x), 0.0, -23.0), 0.0, Vector3(1.2, 1.2, 1.2))
		_place_prop(fence_path, Vector3(float(x), 0.0, 19.0), 0.0, Vector3(1.2, 1.2, 1.2))
	for z in range(-20, 20, 4):
		_place_prop(fence_path, Vector3(-24.0, 0.0, float(z)), 90.0, Vector3(1.2, 1.2, 1.2))
		_place_prop(fence_path, Vector3(24.0, 0.0, float(z)), 90.0, Vector3(1.2, 1.2, 1.2))

	# Lush Stylized Nature pine & broadleaf forest ring outside the fence
	var tree_paths: PackedStringArray = [
		"res://assets/models/nature/Pine_1.gltf",
		"res://assets/models/nature/Pine_2.gltf",
		"res://assets/models/nature/Pine_3.gltf",
		"res://assets/models/nature/CommonTree_1.gltf",
		"res://assets/models/nature/CommonTree_2.gltf",
		"res://assets/models/nature/CommonTree_4.gltf",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 60606
	for k in 36:
		var ang: float = float(k) * TAU / 36.0 + rng.randf_range(-0.06, 0.06)
		var rad: float = rng.randf_range(29.0, 39.0)
		var tx: float = cos(ang) * rad
		var tz: float = sin(ang) * rad - 2.0
		var tp: String = tree_paths[rng.randi() % tree_paths.size()]
		var sc: float = rng.randf_range(1.15, 1.55)
		_place_prop(tp, Vector3(tx, 0.0, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc))

	# Decorative weapon racks, barrels & banners framing the courtyard
	_place_prop("res://assets/models/props/WeaponStand.gltf", Vector3(-11.5, 0.0, 4.0), 40.0, Vector3(1.2, 1.2, 1.2))
	_place_prop("res://assets/models/props/Barrel.gltf", Vector3(-12.5, 0.0, 6.2), 15.0, Vector3(1.15, 1.15, 1.15))
	_place_prop("res://assets/models/village/Prop_Wagon.gltf", Vector3(12.5, 0.0, 7.0), -135.0, Vector3(1.1, 1.1, 1.1))
	_place_prop("res://assets/models/props/Banner_2.gltf", Vector3(-9.5, 0.0, -7.5), 25.0, Vector3(1.2, 1.2, 1.2))
	_place_prop("res://assets/models/props/Banner_2.gltf", Vector3(9.5, 0.0, -7.5), -25.0, Vector3(1.2, 1.2, 1.2))


func _spawn_training_stations() -> void:
	# 1. West Station: Combat Training Dummy
	var dummy := TrainingDummy.new()
	dummy.position = Vector3(-7.5, 0.0, -2.5)
	dummy.rotation_degrees.y = 45.0
	landmarks_root.add_child(dummy)
	_spawn_sign(Vector3(-7.5, 2.75, -2.5), "COMBAT DUMMY\nPractice Light & Heavy Combos")

	# 2. East Station: Non-lethal Sparring Puglin for Parry & Guard Break practice
	_spawn_sparring_puglin()
	_spawn_sign(Vector3(8.5, 3.0, -4.5), "PARRY SPARRING RING\nParry to shatter the Yellow Guard Bar!")

	# 3. South-West Station: Training Sanctuary Bonfire
	var bonfire := SanctuaryBonfire.new()
	bonfire.configure("Training Bonfire")
	bonfire.position = Vector3(-6.0, 0.0, 6.0)
	landmarks_root.add_child(bonfire)
	_spawn_sign(Vector3(-6.0, 2.55, 6.0), "SANCTUARY BONFIRE\nRest to Refill Crimson Flasks")

	# 4. North Archway: Glowing Departure Gate to Ashenvale Open World!
	_gate = TutorialGate.new()
	_gate.position = Vector3(0.0, 0.0, -22.0)
	landmarks_root.add_child(_gate)


func _spawn_sparring_puglin() -> void:
	var en := EnemyBase.new()
	en.ignore_outpost_safe_zone = true
	landmarks_root.add_child(en)
	en.configure("puglin_scout", Vector3(8.5, 0.05, -4.5), null, false)
	en.display_name = "Sparring Puglin"
	en.enemy_died.connect(_on_sparring_enemy_died)
	_sparring_enemy = en


func _on_sparring_enemy_died(_e: EnemyBase) -> void:
	_sparring_enemy = null
	_sparring_respawn_timer = 4.0
	GameManager.notify("Sparring Puglin defeated! Respawning a fresh sparring partner in 4s...")


func _spawn_sign(pos: Vector3, txt: String) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.93, 0.68, 0.94)
	lbl.outline_modulate = Color(0.06, 0.05, 0.08, 1.0)
	lbl.outline_size = 7
	lbl.font_size = 20
	lbl.pixel_size = 0.006
	if ResourceLoader.exists(ALAGARD_PATH):
		lbl.font = load(ALAGARD_PATH) as Font
	landmarks_root.add_child(lbl)


func _place_prop(path: String, pos: Vector3, yaw_deg: float, sc: Vector3) -> void:
	if not ResourceLoader.exists(path):
		return
	var pk: PackedScene = load(path) as PackedScene
	if pk == null:
		return
	var inst: Node3D = pk.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	landmarks_root.add_child(inst)


func _build_tutorial_tracker_ui() -> void:
	_tut_layer = CanvasLayer.new()
	_tut_layer.layer = 5
	add_child(_tut_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	margin.offset_left = -356.0
	margin.offset_top = 14.0
	margin.offset_right = -14.0
	margin.offset_bottom = 310.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_layer.add_child(margin)

	_tut_panel = PanelContainer.new()
	_tut_panel.theme = UIThemeFactory.get_theme()
	_tut_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_compact_hud_panel_style())
	_tut_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_tut_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_child(box)

	var header := Label.new()
	header.text = "TRAINING GROUNDS GUIDE"
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	box.add_child(header)

	_progress_lbl = Label.new()
	_progress_lbl.add_theme_font_size_override("font_size", 13)
	_progress_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.86))
	box.add_child(_progress_lbl)

	for i in 5:
		var sl := Label.new()
		sl.add_theme_font_size_override("font_size", 13)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(316, 0)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(sl)
		_step_labels.append(sl)


func _on_input_mode_changed(using_pad: bool) -> void:
	_using_gamepad = using_pad
	_refresh_tutorial_ui()


func _on_tutorial_event(event_id: String) -> void:
	if not _flags.has(event_id) or bool(_flags[event_id]):
		return
	_flags[event_id] = true
	AudioManager.play_ui("select", -7.0, 1.15)
	_refresh_tutorial_ui()


func _is_step_done(step_idx: int) -> bool:
	match step_idx:
		0:
			return bool(_flags["move"]) and bool(_flags["sprint"]) and bool(_flags["dodge"])
		1:
			return bool(_flags["light_attack"]) and bool(_flags["heavy_attack"])
		2:
			return bool(_flags["parry"]) or bool(_flags["guard_break"])
		3:
			return bool(_flags["skill_cast"]) and bool(_flags["flask_or_rest"])
		4:
			return bool(_flags["item_dropped"]) and bool(_flags["item_picked_up"])
	return false


func _refresh_tutorial_ui() -> void:
	var texts: PackedStringArray = PackedStringArray()
	if _using_gamepad:
		texts = PackedStringArray([
			"1. Move (LS), Toggle Sprint (L3) & Dodge Roll (B)",
			"2. Strike Dummy: Light (X/RB) & Heavy (Y/RT)",
			"3. Parry Sparring Puglin (LB Tap) to Break Guard",
			"4. Cast Skill (LT+X/Y/B/A) & Flask (D-Pad ↑) / Bonfire",
			"5. Open Bag (LT+Back), Drop Item (X), Pick Up (X/Y)",
		])
	else:
		texts = PackedStringArray([
			"1. Move (WASD), Sprint (Shift) & Dodge Roll (Q)",
			"2. Strike Dummy: Light (LMB) & Heavy (RMB)",
			"3. Parry Sparring Puglin ([B]) to Break Guard",
			"4. Cast Skill ([1-4]) & Flask ([F]) / Rest at Bonfire",
			"5. Open Bag ([I]), Drop Item ([X]), Pick Up ([E])",
		])

	var done_count: int = 0
	for i in 5:
		var ok: bool = _is_step_done(i)
		if ok:
			done_count += 1
		if i < _step_labels.size():
			_step_labels[i].text = ("[✓] " if ok else "[ ] ") + texts[i]
			_step_labels[i].add_theme_color_override("font_color", Color(0.54, 0.98, 0.56) if ok else Color(0.95, 0.93, 0.86))

	if _progress_lbl != null:
		if done_count >= 5:
			_progress_lbl.text = "5/5 COMPLETE! Step through the North Gate!"
			_progress_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
		else:
			_progress_lbl.text = "Completed %d / 5  (or use North Gate to skip)" % done_count
			_progress_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.86))

	if done_count >= 5 and not _graduated:
		_graduated = true
		if _gate != null:
			_gate.set_training_complete(true)
		GameManager.add_gold(100)
		GameManager.add_xp(100)
		AudioManager.play_sfx("level_up", -3.0)
		GameManager.notify("TRAINING COMPLETE! +100g & +100 XP! Walk through the glowing North Gate to enter Ashenvale!")


func _process(delta: float) -> void:
	# Keep tutorial stress-free: auto-mend hero if HP dips below 28% during sparring!
	if GameManager.hp < GameManager.max_hp * 0.28 and not player.is_dead():
		GameManager.hp = GameManager.max_hp
		GameManager.stats_changed.emit()
		DamageNumber.spawn(self, player.global_position + Vector3(0.0, 2.0, 0.0), "TRAINING HEAL", "heal")

	if _sparring_respawn_timer > 0.0:
		_sparring_respawn_timer -= delta
		if _sparring_respawn_timer <= 0.0:
			_sparring_respawn_timer = -1.0
			_spawn_sparring_puglin()


func respawn_player_at_outpost() -> void:
	player.respawn_at(Vector3(0.0, 0.25, 11.5))
	GameManager.notify("Reset at Training Grounds.")


func get_time_of_day() -> float:
	return 0.34


func advance_time_of_day(_delta_t: float) -> void:
	GameManager.notify("Training Grounds remain sunlit for clear practice!")
