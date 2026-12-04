extends Node3D
## 480m x 480m 4-Biome Stylized Nature Open World for Ashenvale ARPG.
## Showcases all 68 Stylized Nature MegaKit models + Ranger Outpost & Ancient Ruins landmarks
## with seamless 4x4 chunked terrain, giant mossy & desert sandstone cliffs, MultiMesh foliage carpets,
## dynamic Day/Sunset/Night Sky Shader, and biome region detection.

signal biome_changed(biome_name: String, biome_subtitle: String)
signal time_of_day_updated(label: String, is_night: bool)

const FOLIAGE_SHADER_PATH := "res://assets/shaders/terrain/stylized_foliage.gdshader"
const DESERT_ROCK_TEX_PATH := "res://assets/models/nature/Rocks_Desert_Diffuse.png"

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var terrain_holder: Node3D = $TerrainHolder
@onready var landmarks_root: Node3D = $Landmarks
@onready var player: PlayerController = $Player
@onready var hud: CanvasLayer = $ExplorationHUD

var terrain: StylizedTerrain = null
var _sky_mat: ShaderMaterial = null
var _foliage_shader: Shader = null
var _desert_rock_tex: Texture2D = null
var _camp_lights: Array[OmniLight3D] = []

var _time_of_day: float = 0.28 # 0.0=midnight, 0.25=morning, 0.5=noon, 0.72=sunset, 0.9=night
var _current_biome: String = ""
var _biome_check_timer: float = 0.0
var _last_time_label: String = ""


func _ready() -> void:
	_foliage_shader = load(FOLIAGE_SHADER_PATH) as Shader if ResourceLoader.exists(FOLIAGE_SHADER_PATH) else null
	_desert_rock_tex = load(DESERT_ROCK_TEX_PATH) as Texture2D if ResourceLoader.exists(DESERT_ROCK_TEX_PATH) else null

	_setup_sky_shader()
	_build_open_world_terrain()
	_build_ranger_outpost()
	_build_biome_landmarks_and_cliffs()
	_populate_biomes_trees()
	_scatter_open_world_foliage()

	# Place player cleanly on the central Ranger Outpost square facing North down the trail
	var spawn_y: float = terrain.get_height(0.0, 5.5) + 0.15
	player.global_position = Vector3(0.0, spawn_y, 5.5)
	player.terrain_ref = terrain

	if hud.has_method("bind_world"):
		hud.call("bind_world", self, player)

	_apply_lighting_for_time()
	_check_player_biome(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_N:
			advance_time_of_day(0.14)


func advance_time_of_day(step: float = 0.14) -> void:
	_time_of_day = fmod(_time_of_day + step, 1.0)
	_apply_lighting_for_time()
	AudioManager.play_ui("swipe", -8.0)


func _process(delta: float) -> void:
	# Gentle 6-minute full day/night cycle
	_time_of_day = fmod(_time_of_day + delta * 0.0028, 1.0)
	_apply_lighting_for_time()

	# Flicker camp torches gently
	var flick_t: float = float(Time.get_ticks_msec()) * 0.007
	for idx in _camp_lights.size():
		var l: OmniLight3D = _camp_lights[idx]
		l.light_energy = 2.1 + sin(flick_t + float(idx) * 1.7) * 0.25

	_biome_check_timer += delta
	if _biome_check_timer >= 0.45:
		_biome_check_timer = 0.0
		_check_player_biome(false)


func _setup_sky_shader() -> void:
	var shader_path: String = "res://assets/shaders/sky/shader/main.gdshader"
	if not ResourceLoader.exists(shader_path):
		return
	var sky_shader: Shader = load(shader_path) as Shader
	if sky_shader == null:
		return
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sky_shader
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_01.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_01", load("res://assets/shaders/sky/textures/clouds/clouds_01.tres"))
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_02.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_02", load("res://assets/shaders/sky/textures/clouds/clouds_02.tres"))
	_sky_mat.set_shader_parameter("sky_day", Color(0.18, 0.60, 0.94, 1.0))
	_sky_mat.set_shader_parameter("horizon_day", Color(0.84, 0.94, 0.97, 1.0))
	_sky_mat.set_shader_parameter("cloud_density", 0.72)
	_sky_mat.set_shader_parameter("wind_speed", Vector2(0.04, 0.02))

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	world_env.environment.background_mode = Environment.BG_SKY
	world_env.environment.sky = sky


func _apply_lighting_for_time() -> void:
	# Convert 0..1 day progress to elevation (-1 at midnight, +1 at noon)
	var day_wave: float = -cos(_time_of_day * TAU)
	var sun_pitch: float = lerpf(15.0, -68.0, clampf((day_wave + 0.2) / 1.2, 0.0, 1.0))
	sun.rotation_degrees.x = sun_pitch
	sun.rotation_degrees.y = -35.0 + _time_of_day * 160.0

	var is_night: bool = day_wave < -0.12
	var sunset_amt: float = clampf(1.0 - absf(day_wave) * 3.2, 0.0, 1.0)
	var day_amt: float = clampf((day_wave + 0.1) * 1.3, 0.0, 1.0)

	sun.light_energy = lerpf(0.28, 1.55, day_amt)
	var day_sun := Color(1.0, 0.96, 0.85)
	var sunset_sun := Color(1.0, 0.58, 0.28)
	var moon_col := Color(0.42, 0.56, 0.86)
	sun.light_color = moon_col.lerp(day_sun, day_amt).lerp(sunset_sun, sunset_amt * 0.75)

	var env: Environment = world_env.environment
	env.ambient_light_energy = lerpf(0.26, 0.68, day_amt)
	env.fog_light_color = Color(0.14, 0.19, 0.30).lerp(Color(0.80, 0.89, 0.94), day_amt).lerp(Color(0.86, 0.56, 0.38), sunset_amt * 0.6)

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("day_night_mix", clampf(day_wave, -0.85, 0.92))

	var label: String = "Midday"
	if _time_of_day < 0.18 or _time_of_day >= 0.86:
		label = "Starry Night"
	elif _time_of_day < 0.34:
		label = "Morning"
	elif _time_of_day < 0.62:
		label = "Midday"
	elif _time_of_day < 0.76:
		label = "Golden Hour"
	else:
		label = "Dusk"

	if label != _last_time_label:
		_last_time_label = label
		time_of_day_updated.emit(label, is_night)


func _check_player_biome(force: bool) -> void:
	var p: Vector3 = player.global_position
	var b_name: String = "Emerald Pine Glade"
	var b_sub: String = "Sunlit Wildwood & Ranger Outpost"

	if p.z < -68.0 and absf(p.x) < 95.0:
		b_name = "Shadowed Twisted Grove"
		b_sub = "Overgrown Ruins & Corrupted Woods"
	elif p.x > 52.0:
		b_name = "Amber Autumn Ridge"
		b_sub = "Golden Hills & Mossy Cliff Overlooks"
	elif p.x < -52.0:
		b_name = "Sunbleached Badlands"
		b_sub = "Sandstone Mesas & Ancient Stone Trails"
	elif p.length() < 26.0:
		b_name = "Ashenvale Outpost"
		b_sub = "Safe Haven of the Wildwood Rangers"

	if force or b_name != _current_biome:
		_current_biome = b_name
		biome_changed.emit(b_name, b_sub)


func _build_open_world_terrain() -> void:
	terrain = StylizedTerrain.new()
	terrain.name = "AshenvaleOpenTerrain"
	terrain.terrain_size = Vector2(480.0, 480.0)
	terrain.chunk_grid = Vector2i(4, 4)
	terrain.subdivisions_per_chunk = 36
	terrain.hill_amplitude = 9.5
	terrain.open_world_mode = true
	terrain.generate_collision = true
	terrain.configure_noise(4242)
	terrain_holder.add_child(terrain)
	terrain.build_terrain()


func _build_ranger_outpost() -> void:
	# Central cobblestone outpost square (0, 0)
	for x in range(-3, 4):
		for z in range(-2, 4):
			var px: float = float(x) * 2.0
			var pz: float = float(z) * 2.0
			_place("res://assets/models/village/Floor_Brick.gltf", Vector3(px, terrain.get_height(px, pz) + 0.02, pz), 0.0, Vector3.ONE, false)

	# Cozy Ranger Cottages on West & East edges of the camp clearing
	_build_cottage(Vector3(-13.5, terrain.get_height(-13.5, 2.0) - 0.1, 2.0), 82.0)
	_build_cottage(Vector3(13.5, terrain.get_height(13.5, 2.0) - 0.1, 2.0), -82.0)

	# Wooden camp fences framing the North & South entrances
	for fx in [-10.0, -7.8, 7.8, 10.0]:
		_place("res://assets/models/village/Prop_WoodenFence_Single.gltf", Vector3(fx, terrain.get_height(fx, -8.5), -8.5), 0.0, Vector3.ONE, true, Vector3(2.1, 1.3, 0.4))

	# Blacksmith Corner (West)
	_place_grounded("res://assets/models/props/Anvil.gltf", -6.5, -1.5, 35.0, Vector3(1.2, 1.2, 1.2), true, Vector3(1.2, 1.0, 1.0))
	_place_grounded("res://assets/models/props/WeaponStand.gltf", -8.0, -2.5, 45.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Whetstone.gltf", -6.0, -3.2, 20.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Barrel.gltf", -7.8, 0.5, 0.0, Vector3.ONE, true)
	_place_torch(-5.6, -0.5)

	# Alchemy & Provision Stall (East)
	_place_grounded("res://assets/models/props/Stall_Empty.gltf", 7.2, -1.8, -32.0, Vector3.ONE, true, Vector3(2.4, 2.2, 1.6))
	_place_grounded("res://assets/models/props/Cauldron.gltf", 5.6, -2.0, 0.0, Vector3(1.2, 1.2, 1.2), true)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", 6.8, 0.6, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Carrot.gltf", 8.0, 1.4, -20.0, Vector3.ONE, true)
	_place_torch(5.5, -0.3)

	# Training Dummy, Supply Wagon, Chest & Lanterns
	_place_grounded("res://assets/models/props/Dummy.gltf", 5.2, 6.4, -140.0, Vector3(1.15, 1.15, 1.15), true, Vector3(0.9, 1.8, 0.9))
	_place_grounded("res://assets/models/props/Chest_Wood.gltf", -5.2, 6.2, 145.0, Vector3(1.25, 1.25, 1.25), true)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", -3.0, 11.8, 22.0, Vector3.ONE, true, Vector3(2.5, 1.8, 4.0))
	_place_torch(-3.5, -8.2)
	_place_torch(3.5, -8.2)


func _build_cottage(origin: Vector3, yaw_deg: float) -> void:
	var cottage := Node3D.new()
	cottage.position = origin
	cottage.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(cottage)

	var parts: Array = [
		["Wall_Plaster_Door_Round.gltf", Vector3(0, 0, 2), 0.0],
		["Wall_Plaster_Window_Wide_Round.gltf", Vector3(-2, 0, 2), 0.0],
		["Wall_Plaster_Window_Wide_Round.gltf", Vector3(2, 0, 2), 0.0],
		["Wall_Plaster_Straight.gltf", Vector3(0, 0, -2), 180.0],
		["Wall_Plaster_Straight.gltf", Vector3(-2, 0, -2), 180.0],
		["Wall_Plaster_Straight.gltf", Vector3(2, 0, -2), 180.0],
		["Wall_UnevenBrick_Straight.gltf", Vector3(-3, 0, 0), -90.0],
		["Wall_UnevenBrick_Straight.gltf", Vector3(3, 0, 0), 90.0],
		["Door_1_Round.gltf", Vector3(0, 0, 2), 0.0],
		["Roof_RoundTiles_6x6.gltf", Vector3(0, 3.0, 0), 0.0],
		["Prop_Chimney.gltf", Vector3(1.8, 4.2, -0.8), 0.0],
	]
	for p in parts:
		var ppath: String = "res://assets/models/village/" + str(p[0])
		if ResourceLoader.exists(ppath):
			var pk: PackedScene = load(ppath) as PackedScene
			if pk != null:
				var inst: Node3D = pk.instantiate() as Node3D
				inst.position = p[1] as Vector3
				inst.rotation_degrees.y = float(p[2])
				cottage.add_child(inst)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.4, 4.2, 4.4)
	col.shape = box
	col.position = Vector3(0.0, 2.1, 0.0)
	body.add_child(col)
	cottage.add_child(body)


func _build_biome_landmarks_and_cliffs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001

	# 1. Winding stone stepping-stones along the Desert & Forest roads (like Reference Image 1!)
	for i in range(-28, 29):
		var z: float = float(i) * 5.8
		if absf(z) < 12.0:
			continue
		var x: float = terrain.get_trail_center_x(z) + rng.randf_range(-0.9, 0.9)
		var path_model: String = "RockPath_Round_Wide.gltf" if i % 2 == 0 else "RockPath_Square_Wide.gltf"
		_place_grounded("res://assets/models/nature/" + path_model, x, z, rng.randf_range(0.0, 360.0), Vector3(1.35, 1.0, 1.35), false)

	for i in range(-28, 29):
		var x: float = float(i) * 5.8
		if absf(x) < 14.0:
			continue
		var z: float = terrain.get_crossroad_center_z(x) + rng.randf_range(-0.9, 0.9)
		var path_model: String = "RockPath_Round_Small_%d.gltf" % ((absi(i) % 3) + 1)
		_place_grounded("res://assets/models/nature/" + path_model, x, z, rng.randf_range(0.0, 360.0), Vector3(1.4, 1.0, 1.4), false)

	# 2. Giant Stacked Cliff Outcrops across Autumn Ridge (Mossy) & Badlands (Desert Sandstone!)
	var rock_models: Array[String] = [
		"res://assets/models/nature/Rock_Medium_1.gltf",
		"res://assets/models/nature/Rock_Medium_2.gltf",
		"res://assets/models/nature/Rock_Medium_3.gltf",
	]
	for i in 68:
		var rx: float = rng.randf_range(-205.0, 205.0)
		var rz: float = rng.randf_range(-205.0, 205.0)
		if Vector2(rx, rz).length() < 34.0:
			continue
		if terrain.get_trail_mask(rx, rz, 6.5) > 0.25:
			continue
		var r_scale: float = rng.randf_range(3.2, 7.8)
		var r_height_mult: float = rng.randf_range(0.9, 1.55)
		var ry: float = terrain.get_height(rx, rz) - r_scale * 0.25
		var rock: Node3D = _place(
			rock_models[i % rock_models.size()],
			Vector3(rx, ry, rz),
			rng.randf_range(0.0, 360.0),
			Vector3(r_scale, r_scale * r_height_mult, r_scale),
			true,
			Vector3(1.6, 1.4, 1.6)
		)
		# Apply Desert Sandstone texture in the Western Badlands (matching Reference Image 1!)
		if rx < -42.0 and _desert_rock_tex != null:
			_override_albedo_texture(rock, _desert_rock_tex)

	# 3. Overgrown Ancient Stone Ruins in the Shadowed Twisted Grove (North: z = -115)
	var ruin_origin := Vector3(terrain.get_trail_center_x(-115.0), terrain.get_height(terrain.get_trail_center_x(-115.0), -115.0) - 0.1, -115.0)
	_place("res://assets/models/village/Wall_Arch.gltf", ruin_origin, 0.0, Vector3(1.35, 1.35, 1.35), false)
	_place("res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(-3.8, 0.0, 0.5), 18.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.4, 3.0, 0.8))
	_place("res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(3.8, 0.0, 0.5), -18.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.4, 3.0, 0.8))
	_place("res://assets/models/village/Prop_Vine1.gltf", ruin_origin + Vector3(-2.6, 0.4, 0.9), 0.0, Vector3(1.3, 1.3, 1.3), false)
	_place("res://assets/models/village/Prop_Vine4.gltf", ruin_origin + Vector3(2.6, 0.4, 0.9), 180.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch(ruin_origin.x - 2.6, ruin_origin.z + 1.8)
	_place_torch(ruin_origin.x + 2.6, ruin_origin.z + 1.8)

	# 4. Northern Boss Sanctuary Ring (z = -168)
	var boss_x: float = terrain.get_trail_center_x(-168.0)
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var bx: float = boss_x + cos(ang) * 14.0
		var bz: float = -168.0 + sin(ang) * 14.0
		_place_grounded("res://assets/models/nature/Rock_Medium_2.gltf", bx, bz, rad_to_deg(ang), Vector3(2.8, 3.6, 2.8), true, Vector3(1.5, 1.8, 1.5))
		_place_torch(boss_x + cos(ang) * 10.5, -168.0 + sin(ang) * 10.5)
	_place_grounded("res://assets/models/props/Chest_Wood.gltf", boss_x, -176.0, 0.0, Vector3(1.4, 1.4, 1.4), true)

	# 5. Eastern Autumn Overlook Chest & Western Badlands Desert Shrine
	_place_grounded("res://assets/models/props/Chest_Wood.gltf", 125.0, terrain.get_crossroad_center_z(125.0) - 8.0, -45.0, Vector3(1.35, 1.35, 1.35), true)
	_place_torch(123.0, terrain.get_crossroad_center_z(125.0) - 6.5)

	_place_grounded("res://assets/models/props/Chest_Wood.gltf", -130.0, terrain.get_crossroad_center_z(-130.0) + 9.0, 120.0, Vector3(1.35, 1.35, 1.35), true)
	_place_torch(-128.0, terrain.get_crossroad_center_z(-130.0) + 7.5)


func _populate_biomes_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24680

	var common_trees: Array[String] = [
		"res://assets/models/nature/CommonTree_1.gltf",
		"res://assets/models/nature/CommonTree_2.gltf",
		"res://assets/models/nature/CommonTree_3.gltf",
		"res://assets/models/nature/CommonTree_4.gltf",
		"res://assets/models/nature/CommonTree_5.gltf",
	]
	var pine_trees: Array[String] = [
		"res://assets/models/nature/Pine_1.gltf",
		"res://assets/models/nature/Pine_2.gltf",
		"res://assets/models/nature/Pine_3.gltf",
		"res://assets/models/nature/Pine_4.gltf",
		"res://assets/models/nature/Pine_5.gltf",
	]
	var twisted_trees: Array[String] = [
		"res://assets/models/nature/TwistedTree_1.gltf",
		"res://assets/models/nature/TwistedTree_2.gltf",
		"res://assets/models/nature/TwistedTree_3.gltf",
		"res://assets/models/nature/TwistedTree_4.gltf",
		"res://assets/models/nature/TwistedTree_5.gltf",
	]
	var dead_trees: Array[String] = [
		"res://assets/models/nature/DeadTree_1.gltf",
		"res://assets/models/nature/DeadTree_2.gltf",
		"res://assets/models/nature/DeadTree_3.gltf",
		"res://assets/models/nature/DeadTree_4.gltf",
		"res://assets/models/nature/DeadTree_5.gltf",
	]

	for i in 260:
		var tx: float = rng.randf_range(-205.0, 205.0)
		var tz: float = rng.randf_range(-205.0, 205.0)
		if Vector2(tx, tz).length() < 26.0:
			continue # Keep Ranger Outpost open
		if terrain.get_trail_mask(tx, tz, 5.2) > 0.25:
			continue # Keep roads clear
		if Vector2(tx, tz).distance_to(Vector2(terrain.get_trail_center_x(-168.0), -168.0)) < 16.0:
			continue # Keep Boss Sanctuary open

		var weights: Color = terrain.get_biome_weights(tx, tz)
		var sc: float = rng.randf_range(1.15, 1.85)
		var ty: float = terrain.get_height(tx, tz) - 0.18
		var tree_node: Node3D = null

		if tz < -68.0 and absf(tx) < 95.0:
			# Shadowed Twisted Grove (North)
			var path_t: String = twisted_trees[i % twisted_trees.size()] if rng.randf() < 0.72 else dead_trees[i % dead_trees.size()]
			tree_node = _place(path_t, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
			_apply_tree_foliage(tree_node, Color(0.28, 0.52, 0.44))
		elif weights.b > 0.45:
			# Sunbleached Badlands (West — sparse DeadTrees like Reference Image 1!)
			if rng.randf() < 0.55:
				continue
			tree_node = _place(dead_trees[i % dead_trees.size()], Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.75, 3.0, 0.75))
		elif weights.g > 0.45:
			# Amber Autumn Ridge (East — vibrant orange/gold trees like Reference Image 2!)
			var path_a: String = common_trees[i % common_trees.size()] if rng.randf() < 0.8 else twisted_trees[i % twisted_trees.size()]
			tree_node = _place(path_a, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
			var aut_col: Color = Color(1.0, 0.48, 0.14) if i % 2 == 0 else Color(0.98, 0.72, 0.18)
			_apply_tree_foliage(tree_node, aut_col)
		else:
			# Emerald Pine Glade (Center & South — lush pines & green trees like Reference Image 3!)
			var path_g: String = pine_trees[i % pine_trees.size()] if rng.randf() < 0.55 else common_trees[i % common_trees.size()]
			tree_node = _place(path_g, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
			_apply_tree_foliage(tree_node, Color(0.68, 0.96, 0.30))
			# Occasional shelf mushrooms on emerald forest trunks (like Reference Image 3!)
			if i % 7 == 0:
				_place("res://assets/models/nature/Mushroom_Laetiporus.gltf", Vector3(tx + 0.35, ty + 0.95, tz), rng.randf_range(0.0, 360.0), Vector3(0.9, 0.9, 0.9), false)


func _scatter_open_world_foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55119

	var green_grass: Array[Transform3D] = []
	var autumn_grass: Array[Transform3D] = []
	var desert_shrubs: Array[Transform3D] = []
	var flowers_a: Array[Transform3D] = []
	var flowers_b: Array[Transform3D] = []
	var clovers: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var mushrooms: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []

	for i in 2600:
		var x: float = rng.randf_range(-195.0, 195.0)
		var z: float = rng.randf_range(-195.0, 195.0)
		if Vector2(x, z).length() < 15.0:
			continue
		if terrain.get_trail_mask(x, z, 3.2) > 0.32:
			if i % 6 == 0:
				var py: float = terrain.get_height(x, z) + 0.01
				var pb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3))
				pebbles.append(Transform3D(pb, Vector3(x, py, z)))
			continue

		var y: float = terrain.get_height(x, z) - 0.04
		var sc: float = rng.randf_range(0.95, 1.65)
		var basis: Basis = Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		var xf := Transform3D(basis, Vector3(x, y, z))

		var w: Color = terrain.get_biome_weights(x, z)
		if w.b > 0.45:
			# Badlands sparse crimson/ochre tufts & pebbles
			if i % 5 == 0:
				desert_shrubs.append(xf)
			elif i % 4 == 0:
				pebbles.append(xf)
		elif w.g > 0.45:
			# Autumn Ridge golden wispy grass & wildflowers
			autumn_grass.append(xf)
			if i % 7 == 0:
				flowers_b.append(xf)
			elif i % 11 == 0:
				bushes.append(xf)
		else:
			# Emerald Glade & Twisted Grove lush carpets
			green_grass.append(xf)
			if z < -68.0 and i % 6 == 0:
				mushrooms.append(xf)
			elif i % 7 == 0:
				flowers_a.append(xf)
			elif i % 6 == 0:
				clovers.append(xf)
			elif i % 9 == 0:
				ferns.append(xf)
			elif i % 13 == 0:
				bushes.append(xf)

	terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Tall.gltf", green_grass, Color(0.55, 0.92, 0.24))
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Tall.gltf", autumn_grass, Color(0.98, 0.72, 0.20))
	terrain.scatter_multimesh("res://assets/models/nature/Plant_7_Big.gltf", desert_shrubs, Color(0.86, 0.34, 0.14))
	terrain.scatter_multimesh("res://assets/models/nature/Flower_3_Group.gltf", flowers_a)
	terrain.scatter_multimesh("res://assets/models/nature/Flower_4_Group.gltf", flowers_b)
	terrain.scatter_multimesh("res://assets/models/nature/Clover_1.gltf", clovers)
	terrain.scatter_multimesh("res://assets/models/nature/Fern_1.gltf", ferns)
	terrain.scatter_multimesh("res://assets/models/nature/Bush_Common_Flowers.gltf", bushes)
	terrain.scatter_multimesh("res://assets/models/nature/Mushroom_Common.gltf", mushrooms)
	terrain.scatter_multimesh("res://assets/models/nature/Pebble_Round_2.gltf", pebbles)


func _apply_tree_foliage(node: Node, tint: Color) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				var mname: String = sm.resource_name.to_lower()
				if mname.contains("leaves") or mname.contains("leaf") or mname.contains("pine"):
					if _foliage_shader != null and sm.albedo_texture != null:
						var sh := ShaderMaterial.new()
						sh.shader = _foliage_shader
						sh.set_shader_parameter("leaf_texture", sm.albedo_texture)
						sh.set_shader_parameter("color_top", tint)
						sh.set_shader_parameter("color_bottom", tint.darkened(0.38))
						sh.set_shader_parameter("wind_strength", 0.085)
						mi.set_surface_override_material(surf, sh)
	for child in node.get_children():
		_apply_tree_foliage(child, tint)


func _override_albedo_texture(node: Node, tex: Texture2D) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_texture = tex
				mi.set_surface_override_material(surf, dup)
	for child in node.get_children():
		_override_albedo_texture(child, tex)


func _place_torch(x: float, z: float) -> void:
	var y: float = terrain.get_height(x, z)
	_place("res://assets/models/props/Torch_Metal.gltf", Vector3(x, y, z), 0.0, Vector3.ONE, false)
	var light := OmniLight3D.new()
	light.position = Vector3(x, y + 1.9, z)
	light.light_color = Color(1.0, 0.68, 0.30)
	light.light_energy = 2.1
	light.omni_range = 10.5
	landmarks_root.add_child(light)
	_camp_lights.append(light)


func _place_grounded(
	path: String,
	x: float,
	z: float,
	yaw_deg: float,
	sc: Vector3,
	add_collider: bool = false,
	collider_size: Vector3 = Vector3(1.1, 1.4, 1.1)
) -> Node3D:
	return _place(path, Vector3(x, terrain.get_height(x, z), z), yaw_deg, sc, add_collider, collider_size)


func _place(
	path: String,
	pos: Vector3,
	yaw_deg: float,
	sc: Vector3,
	add_collider: bool = false,
	collider_size: Vector3 = Vector3(1.1, 1.4, 1.1)
) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	landmarks_root.add_child(inst)

	if add_collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collider_size
		col.shape = box
		col.position = Vector3(0.0, collider_size.y * 0.5, 0.0)
		body.add_child(col)
		inst.add_child(body)

	return inst
