extends Node3D
## 320m x 320m Dense, Lively 4-Biome Stylized Nature Open World for Ashenvale ARPG.
## Features:
## - Fixed vivid SkyController (drifting layered clouds, sun/moon orbit, starry night, clear sky fog)
## - Seamless 6m x 6m Medieval Cottages (all 4 walls, corners, gables, centered doors, shutters, stone plinths, chimney smoke)
## - 4 Living Outpost Villager NPCs using ModularCharacterRig + UAL animations
## - ~520 clustered grove trees + ~12,000 batched MultiMesh grass/flower/clover/fern/bush/mushroom/pebble clumps
## - Roadside landmarks every ~30m (campfires, shrines, vine-draped stone ruins, desert obelisks, boss sanctuary)
## - Ambient floating golden sun motes / night fireflies & flickering torch ember particles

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
var _ambient_motes: GPUParticles3D = null

var _time_of_day: float = 0.36 # Bright sunlit morning showing vibrant sky & clouds immediately
var _current_biome: String = ""
var _biome_check_timer: float = 0.0
var _last_time_label: String = ""


func _ready() -> void:
	_foliage_shader = load(FOLIAGE_SHADER_PATH) as Shader if ResourceLoader.exists(FOLIAGE_SHADER_PATH) else null
	_desert_rock_tex = load(DESERT_ROCK_TEX_PATH) as Texture2D if ResourceLoader.exists(DESERT_ROCK_TEX_PATH) else null

	_sky_mat = SkyController.apply_to_environment(world_env, 1.38)
	_build_open_world_terrain()
	_build_ranger_outpost()
	_spawn_outpost_npcs()
	_build_roadside_landmarks_and_cliffs()
	_populate_dense_biome_groves()
	_scatter_dense_clustered_foliage()
	_setup_ambient_world_particles()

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

	# Keep floating sun motes / fireflies centered smoothly around the player!
	if _ambient_motes != null and player != null:
		_ambient_motes.global_position = player.global_position + Vector3(0.0, 2.5, 0.0)

	# Flicker camp & shrine torches gently
	var flick_t: float = float(Time.get_ticks_msec()) * 0.0075
	for idx in _camp_lights.size():
		var l: OmniLight3D = _camp_lights[idx]
		l.light_energy = 2.25 + sin(flick_t + float(idx) * 1.7) * 0.28

	_biome_check_timer += delta
	if _biome_check_timer >= 0.45:
		_biome_check_timer = 0.0
		_check_player_biome(false)


func _apply_lighting_for_time() -> void:
	var info: Dictionary = SkyController.update_day_night(_time_of_day, sun, world_env, _sky_mat)
	var label: String = str(info["label"])
	var is_night: bool = bool(info["is_night"])
	if label != _last_time_label:
		_last_time_label = label
		time_of_day_updated.emit(label, is_night)


func _check_player_biome(force: bool) -> void:
	var p: Vector3 = player.global_position
	var b_name: String = "Emerald Pine Glade"
	var b_sub: String = "Sunlit Wildwood & Lush Meadows"

	if p.z < -48.0 and absf(p.x) < 75.0:
		b_name = "Shadowed Twisted Grove"
		b_sub = "Overgrown Ruins & Corrupted Woods"
	elif p.x > 40.0:
		b_name = "Amber Autumn Ridge"
		b_sub = "Golden Hills & Mossy Cliff Overlooks"
	elif p.x < -40.0:
		b_name = "Sunbleached Badlands"
		b_sub = "Sandstone Mesas & Ancient Stone Trails"
	elif p.length() < 24.0:
		b_name = "Ashenvale Outpost"
		b_sub = "Safe Haven of the Wildwood Rangers"

	if force or b_name != _current_biome:
		_current_biome = b_name
		biome_changed.emit(b_name, b_sub)


func _build_open_world_terrain() -> void:
	terrain = StylizedTerrain.new()
	terrain.name = "AshenvaleOpenTerrain"
	terrain.terrain_size = Vector2(320.0, 320.0)
	terrain.chunk_grid = Vector2i(4, 4)
	terrain.subdivisions_per_chunk = 36
	terrain.hill_amplitude = 8.5
	terrain.open_world_mode = true
	terrain.generate_collision = true
	terrain.configure_noise(4242)
	terrain_holder.add_child(terrain)
	terrain.build_terrain()


func _build_ranger_outpost() -> void:
	# Central cobblestone outpost square (0, 0)
	for x in range(-4, 5):
		for z in range(-3, 5):
			var px: float = float(x) * 2.0
			var pz: float = float(z) * 2.0
			_place("res://assets/models/village/Floor_Brick.gltf", Vector3(px, terrain.get_height(px, pz) + 0.02, pz), 0.0, Vector3.ONE, false)

	# Two COMPLETE, seamless 6m x 6m Medieval Cottages facing into the village square!
	_build_complete_cottage(Vector3(-13.8, terrain.get_height(-13.8, 1.5), 1.5), 84.0)
	_build_complete_cottage(Vector3(13.8, terrain.get_height(13.8, 1.5), 1.5), -84.0)

	# Outpost wooden fences framing the hub perimeter
	for fx in [-10.0, -7.8, -5.6, 5.6, 7.8, 10.0]:
		_place_grounded("res://assets/models/village/Prop_WoodenFence_Single.gltf", fx, -8.5, 0.0, Vector3.ONE, true, Vector3(2.1, 1.3, 0.4))
	for fz in [-5.5, 8.5, 10.7]:
		_place_grounded("res://assets/models/village/Prop_WoodenFence_Single.gltf", -11.5, fz, 90.0, Vector3.ONE, true, Vector3(0.4, 1.3, 2.1))
		_place_grounded("res://assets/models/village/Prop_WoodenFence_Single.gltf", 11.5, fz, 90.0, Vector3.ONE, true, Vector3(0.4, 1.3, 2.1))

	# Blacksmith Forging Area (West)
	_place_grounded("res://assets/models/props/Anvil.gltf", -6.4, -1.5, 35.0, Vector3(1.2, 1.2, 1.2), true, Vector3(1.2, 1.0, 1.0))
	_place_grounded("res://assets/models/props/WeaponStand.gltf", -8.0, -2.6, 45.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Workbench.gltf", -8.2, 0.2, 90.0, Vector3.ONE, true, Vector3(1.8, 1.0, 0.9))
	_place_grounded("res://assets/models/props/Whetstone.gltf", -5.8, -3.2, 20.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Barrel.gltf", -7.6, 2.0, 0.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Crate_Wooden.gltf", -8.8, 2.6, 18.0, Vector3.ONE, true)
	_place_torch(-5.4, -0.4)

	# Herbalist & Market Stall (East)
	_place_grounded("res://assets/models/props/Stall_Empty.gltf", 7.4, -1.6, -32.0, Vector3.ONE, true, Vector3(2.4, 2.2, 1.6))
	_place_grounded("res://assets/models/props/Cauldron.gltf", 5.6, -2.0, 0.0, Vector3(1.2, 1.2, 1.2), true)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", 6.8, 0.6, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Carrot.gltf", 8.0, 1.4, -20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Table_Large.gltf", 7.4, 3.6, 10.0, Vector3.ONE, true, Vector3(1.8, 0.9, 1.0))
	_place_grounded("res://assets/models/props/Stool.gltf", 6.2, 3.8, 0.0, Vector3.ONE, false)
	_place_torch(5.4, -0.3)

	# Training Corner, Supply Wagon, Banners & Gate Torches
	_place_grounded("res://assets/models/props/Dummy.gltf", 5.0, 6.6, -140.0, Vector3(1.15, 1.15, 1.15), true, Vector3(0.9, 1.8, 0.9))
	_place_grounded("res://assets/models/props/Chest_Wood.gltf", -5.2, 6.2, 145.0, Vector3(1.25, 1.25, 1.25), true)
	_place_grounded("res://assets/models/props/Banner_1.gltf", -4.4, -8.2, 0.0, Vector3(1.15, 1.15, 1.15), false)
	_place_grounded("res://assets/models/props/Banner_2.gltf", 4.4, -8.2, 0.0, Vector3(1.15, 1.15, 1.15), false)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", -2.8, 12.2, 22.0, Vector3.ONE, true, Vector3(2.5, 1.8, 4.0))
	_place_torch(-3.6, -8.2)
	_place_torch(3.6, -8.2)
	_place_torch(-3.8, 8.8)
	_place_torch(3.8, 8.8)


## Builds a complete, water-tight 6m x 6m Medieval Village cottage with all 4 walls (3x2m each),
## 4 exterior wooden corner posts, roof gables, centered door, windows+shutters, stone foundation plinth,
## interior dark wood floor, and rising chimney smoke!
func _build_complete_cottage(origin: Vector3, yaw_deg: float) -> void:
	var cottage := Node3D.new()
	cottage.position = origin
	cottage.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(cottage)

	# Solid stone foundation plinth so the cottage sits firmly on rolling ground (never floats!)
	var plinth := MeshInstance3D.new()
	var plinth_box := BoxMesh.new()
	plinth_box.size = Vector3(6.2, 1.2, 6.2)
	var plinth_mat := StandardMaterial3D.new()
	plinth_mat.albedo_color = Color(0.38, 0.36, 0.34)
	plinth_mat.roughness = 0.95
	plinth_box.material = plinth_mat
	plinth.mesh = plinth_box
	plinth.position = Vector3(0.0, -0.58, 0.0)
	cottage.add_child(plinth)

	# 3x3 Dark Wood Floor covering the full 6m x 6m footprint
	for fx in [-2.0, 0.0, 2.0]:
		for fz in [-2.0, 0.0, 2.0]:
			_add_village_part(cottage, "Floor_WoodDark.gltf", Vector3(fx, 0.04, fz), 0.0)

	# Front Wall (+Z = +3, exterior facing +Z -> yaw = 0)
	_add_village_part(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Window_Wide_Round1.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "WindowShutters_Wide_Round_Open.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)

	_add_village_part(cottage, "Wall_Plaster_Door_Round.gltf", Vector3(0.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "DoorFrame_Round_WoodDark.gltf", Vector3(0.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Door_1_Round.gltf", Vector3(-0.52, 0.0, 3.0), 0.0) # Pivoted on left hinge!

	_add_village_part(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Window_Wide_Round1.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "WindowShutters_Wide_Round_Open.gltf", Vector3(2.0, 0.0, 3.0), 0.0)

	# Back Wall (-Z = -3, exterior facing -Z -> yaw = 180)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-2.0, 0.0, -3.0), 180.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(0.0, 0.0, -3.0), 180.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(2.0, 0.0, -3.0), 180.0)

	# Left Wall (-X = -3, 3 full segments so ZERO gaps! Exterior facing -X -> yaw = -90)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, -2.0), -90.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(-3.0, 0.0, 0.0), -90.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, 2.0), -90.0)

	# Right Wall (+X = +3, 3 full segments so ZERO gaps! Exterior facing +X -> yaw = +90)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -2.0), 90.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(3.0, 0.0, 0.0), 90.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, 2.0), 90.0)

	# 4 Wooden Exterior Corner Beams sealing all seams cleanly
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(-3.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(3.0, 0.0, 3.0), 90.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(-3.0, 0.0, -3.0), -90.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(3.0, 0.0, -3.0), 180.0)

	# Roof + Front/Back Brick Gable Triangles + Chimney + Cozy Vines
	_add_village_part(cottage, "Roof_RoundTiles_6x6.gltf", Vector3(0.0, 3.0, 0.0), 0.0)
	_add_village_part(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, 2.95), 0.0)
	_add_village_part(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, -2.95), 180.0)
	_add_village_part(cottage, "Prop_Chimney.gltf", Vector3(1.8, 4.4, -1.0), 0.0)
	_add_village_part(cottage, "Prop_Vine2.gltf", Vector3(-2.95, 0.2, 1.5), -90.0)

	# Gentle chimney smoke plume!
	var smoke := _make_smoke_particles()
	smoke.position = Vector3(1.8, 6.4, -1.0)
	cottage.add_child(smoke)

	# Solid 6.2m x 4.5m x 6.2m collider
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.3, 4.5, 6.3)
	col.shape = box
	col.position = Vector3(0.0, 2.25, 0.0)
	body.add_child(col)
	cottage.add_child(body)


func _add_village_part(parent: Node3D, filename: String, pos: Vector3, yaw_deg: float) -> void:
	var ppath: String = "res://assets/models/village/" + filename
	if not ResourceLoader.exists(ppath):
		return
	var pk: PackedScene = load(ppath) as PackedScene
	if pk == null:
		return
	var inst: Node3D = pk.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	parent.add_child(inst)


func _spawn_outpost_npcs() -> void:
	# 1. Blacksmith Garrick beside the Anvil
	_spawn_npc(
		"Garrick", "Outpost Blacksmith", Vector3(-5.8, 0.0, -2.2), 145.0,
		{"body_type": "male", "skin_tone": "light", "hairstyle": "Hair_Buzzed", "has_beard": true, "hair_color": "#4a3321", "outfit": "peasant", "outfit_variant": 2, "show_hood": false, "show_pauldrons": false},
		"hammer_b", "", false, "NPC_Work"
	)
	# 2. Herbalist Mira beside the Alchemy Cauldron & Market Stall
	_spawn_npc(
		"Mira", "Wildwood Herbalist", Vector3(6.1, 0.0, -1.0), -130.0,
		{"body_type": "female", "skin_tone": "light", "hairstyle": "Hair_Buns", "has_beard": false, "hair_color": "#8c3520", "outfit": "peasant", "outfit_variant": 1, "show_hood": false, "show_pauldrons": false},
		"wand_a", "grimoire_a", false, "NPC_Talk"
	)
	# 3. Watchman Rowan guarding the North Gate with a glowing Torch!
	_spawn_npc(
		"Rowan", "Gate Warden", Vector3(-2.6, 0.0, -7.2), 165.0,
		{"body_type": "male", "skin_tone": "dark", "hairstyle": "Hair_SimpleParted", "has_beard": true, "hair_color": "#1d1d22", "outfit": "ranger", "outfit_variant": 1, "show_hood": true, "show_pauldrons": true},
		"sword_c", "", true, "NPC_Torch"
	)
	# 4. Ranger Scout Elara near the Training Dummy
	_spawn_npc(
		"Elara", "Trail Scout", Vector3(3.4, 0.0, 5.2), -45.0,
		{"body_type": "female", "skin_tone": "dark", "hairstyle": "Hair_Long", "has_beard": false, "hair_color": "#1d1d22", "outfit": "ranger", "outfit_variant": 2, "show_hood": false, "show_pauldrons": true},
		"bow_a", "", false, "NPC_FoldArms"
	)


func _spawn_npc(
	n_name: String,
	n_role: String,
	pos_xz: Vector3,
	yaw_deg: float,
	prof: Dictionary,
	w_id: String,
	off_id: String,
	torch_on: bool,
	anim_state: String
) -> void:
	var npc := VillageNPC.new()
	npc.npc_name = n_name
	npc.npc_role = n_role
	npc.profile = prof
	npc.weapon_id = w_id
	npc.offhand_id = off_id
	npc.hold_torch = torch_on
	npc.idle_state = anim_state
	npc.position = Vector3(pos_xz.x, terrain.get_height(pos_xz.x, pos_xz.z), pos_xz.z)
	npc.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(npc)


func _build_roadside_landmarks_and_cliffs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001

	# 1. Frequent stepping stones along BOTH roads (every 3.5m for visual guidance!)
	for i in range(-36, 37):
		var z: float = float(i) * 3.6
		if absf(z) < 11.0:
			continue
		var x: float = terrain.get_trail_center_x(z) + rng.randf_range(-0.8, 0.8)
		var path_model: String = "RockPath_Round_Wide.gltf" if i % 2 == 0 else "RockPath_Square_Wide.gltf"
		_place_grounded("res://assets/models/nature/" + path_model, x, z, rng.randf_range(0.0, 360.0), Vector3(1.3, 1.0, 1.3), false)

	for i in range(-36, 37):
		var x: float = float(i) * 3.6
		if absf(x) < 13.0:
			continue
		var z: float = terrain.get_crossroad_center_z(x) + rng.randf_range(-0.8, 0.8)
		var path_model: String = "RockPath_Round_Small_%d.gltf" % ((absi(i) % 3) + 1)
		_place_grounded("res://assets/models/nature/" + path_model, x, z, rng.randf_range(0.0, 360.0), Vector3(1.35, 1.0, 1.35), false)

	# 2. Roadside Wayfarer Campfire Rest Stops & Milepost Lanterns every ~32m!
	var camp_spots: Array[Vector2] = [
		Vector2(terrain.get_trail_center_x(-38.0) + 5.5, -38.0),
		Vector2(terrain.get_trail_center_x(42.0) - 5.5, 42.0),
		Vector2(48.0, terrain.get_crossroad_center_z(48.0) + 5.5),
		Vector2(92.0, terrain.get_crossroad_center_z(92.0) - 6.0),
		Vector2(-48.0, terrain.get_crossroad_center_z(-48.0) - 5.5),
		Vector2(-95.0, terrain.get_crossroad_center_z(-95.0) + 6.0),
	]
	for spot in camp_spots:
		_build_roadside_camp(spot.x, spot.y)

	# 3. Dramatic Stacked Cliff Outcrops & Sandstone Mesas across all 4 biomes
	var rock_models: Array[String] = [
		"res://assets/models/nature/Rock_Medium_1.gltf",
		"res://assets/models/nature/Rock_Medium_2.gltf",
		"res://assets/models/nature/Rock_Medium_3.gltf",
	]
	for i in 78:
		var rx: float = rng.randf_range(-142.0, 142.0)
		var rz: float = rng.randf_range(-142.0, 142.0)
		if Vector2(rx, rz).length() < 28.0:
			continue
		if terrain.get_trail_mask(rx, rz, 6.0) > 0.25:
			continue
		var r_scale: float = rng.randf_range(2.8, 7.2)
		var r_height_mult: float = rng.randf_range(0.95, 1.65)
		var ry: float = terrain.get_height(rx, rz) - r_scale * 0.25
		var rock: Node3D = _place(
			rock_models[i % rock_models.size()],
			Vector3(rx, ry, rz),
			rng.randf_range(0.0, 360.0),
			Vector3(r_scale, r_scale * r_height_mult, r_scale),
			true,
			Vector3(1.5, 1.4, 1.5)
		)
		if rx < -35.0 and _desert_rock_tex != null:
			_override_albedo_texture(rock, _desert_rock_tex)

	# 4. Overgrown Ancient Stone Arch Ruins in the Shadowed Twisted Grove (North: z = -76)
	var ruin_x: float = terrain.get_trail_center_x(-76.0)
	var ruin_origin := Vector3(ruin_x, terrain.get_height(ruin_x, -76.0) - 0.1, -76.0)
	_place("res://assets/models/village/Wall_Arch.gltf", ruin_origin, 0.0, Vector3(1.4, 1.4, 1.4), false)
	_place("res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(-3.8, 0.0, 0.5), 18.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.4, 3.0, 0.8))
	_place("res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(3.8, 0.0, 0.5), -18.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.4, 3.0, 0.8))
	_place("res://assets/models/village/Prop_Vine1.gltf", ruin_origin + Vector3(-2.6, 0.4, 0.9), 0.0, Vector3(1.3, 1.3, 1.3), false)
	_place("res://assets/models/village/Prop_Vine4.gltf", ruin_origin + Vector3(2.6, 0.4, 0.9), 180.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch(ruin_origin.x - 2.6, ruin_origin.z + 1.8)
	_place_torch(ruin_origin.x + 2.6, ruin_origin.z + 1.8)

	# 5. Northern Boss Sanctuary Ring (z = -118)
	var boss_x: float = terrain.get_trail_center_x(-118.0)
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var bx: float = boss_x + cos(ang) * 13.0
		var bz: float = -118.0 + sin(ang) * 13.0
		_place_grounded("res://assets/models/nature/Rock_Medium_2.gltf", bx, bz, rad_to_deg(ang), Vector3(2.8, 3.8, 2.8), true, Vector3(1.5, 1.8, 1.5))
		_place_torch(boss_x + cos(ang) * 9.5, -118.0 + sin(ang) * 9.5)
	_place_grounded("res://assets/models/props/Chest_Wood.gltf", boss_x, -125.0, 0.0, Vector3(1.4, 1.4, 1.4), true)


func _build_roadside_camp(cx: float, cz: float) -> void:
	_place_torch(cx, cz)
	_place_grounded("res://assets/models/props/Bench.gltf", cx + 1.8, cz + 0.8, -55.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Barrel.gltf", cx - 1.5, cz + 1.1, 20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Crate_Wooden.gltf", cx - 1.9, cz - 0.6, 40.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Bag.gltf", cx + 1.2, cz - 1.2, 10.0, Vector3.ONE, false)


## Places ~520 trees in tight, natural forest groves framing the roads & meadows (no empty barren gaps!).
func _populate_dense_biome_groves() -> void:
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

	var boss_center := Vector2(terrain.get_trail_center_x(-118.0), -118.0)

	# Generate 115 natural grove centers, each spawning 3-5 tightly grouped trees!
	var tree_counter: int = 0
	for g in 125:
		var gx: float = rng.randf_range(-138.0, 138.0)
		var gz: float = rng.randf_range(-138.0, 138.0)
		var clump_size: int = rng.randi_range(3, 5)
		for k in clump_size:
			var tx: float = gx + rng.randf_range(-7.5, 7.5)
			var tz: float = gz + rng.randf_range(-7.5, 7.5)
			if Vector2(tx, tz).length() < 23.0:
				continue
			if terrain.get_trail_mask(tx, tz, 4.6) > 0.28:
				continue
			if Vector2(tx, tz).distance_to(boss_center) < 15.0:
				continue

			tree_counter += 1
			var weights: Color = terrain.get_biome_weights(tx, tz)
			var sc: float = rng.randf_range(1.1, 1.85)
			var ty: float = terrain.get_height(tx, tz) - 0.18
			var tree_node: Node3D = null

			if tz < -48.0 and absf(tx) < 75.0:
				var path_t: String = twisted_trees[tree_counter % twisted_trees.size()] if rng.randf() < 0.72 else dead_trees[tree_counter % dead_trees.size()]
				tree_node = _place(path_t, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
				_apply_tree_foliage(tree_node, Color(0.28, 0.56, 0.44))
			elif weights.b > 0.45:
				if rng.randf() < 0.62:
					continue # Badlands stay more arid/open with stark DeadTree silhouettes
				tree_node = _place(dead_trees[tree_counter % dead_trees.size()], Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.75, 3.0, 0.75))
			elif weights.g > 0.45:
				var path_a: String = common_trees[tree_counter % common_trees.size()] if rng.randf() < 0.82 else twisted_trees[tree_counter % twisted_trees.size()]
				tree_node = _place(path_a, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
				var aut_col: Color = Color(1.0, 0.46, 0.12) if tree_counter % 2 == 0 else Color(0.98, 0.74, 0.16)
				_apply_tree_foliage(tree_node, aut_col)
			else:
				var path_g: String = pine_trees[tree_counter % pine_trees.size()] if rng.randf() < 0.55 else common_trees[tree_counter % common_trees.size()]
				tree_node = _place(path_g, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3(0.85, 3.2, 0.85))
				_apply_tree_foliage(tree_node, Color(0.62, 0.94, 0.26))
				if tree_counter % 6 == 0:
					_place("res://assets/models/nature/Mushroom_Laetiporus.gltf", Vector3(tx + 0.35, ty + 0.95, tz), rng.randf_range(0.0, 360.0), Vector3(0.9, 0.9, 0.9), false)


## Scatters ~12,000+ dense, clustered grass carpets, flowers, clovers, ferns, bushes, and pebbles
## in tight organic clumps via MultiMeshInstance3D (only ~12 draw calls -> silky smooth FPS!).
func _scatter_dense_clustered_foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55119

	var short_green_grass: Array[Transform3D] = []
	var tall_green_grass: Array[Transform3D] = []
	var short_autumn_grass: Array[Transform3D] = []
	var tall_autumn_grass: Array[Transform3D] = []
	var desert_shrubs: Array[Transform3D] = []
	var flowers_a: Array[Transform3D] = []
	var flowers_b: Array[Transform3D] = []
	var clovers: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var mushrooms: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []

	# 2,400 natural foliage patches x 4-6 tufts each = ~12,000 dense tufts!
	for patch in 2400:
		var px: float = rng.randf_range(-138.0, 138.0)
		var pz: float = rng.randf_range(-138.0, 138.0)
		if Vector2(px, pz).length() < 12.5:
			continue

		var on_trail: bool = terrain.get_trail_mask(px, pz, 2.9) > 0.35
		if on_trail:
			if patch % 3 == 0:
				var py: float = terrain.get_height(px, pz) + 0.01
				var pb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.35))
				pebbles.append(Transform3D(pb, Vector3(px, py, pz)))
			continue

		var w: Color = terrain.get_biome_weights(px, pz)
		var clump_count: int = 2 if w.b > 0.45 else rng.randi_range(4, 6)

		for k in clump_count:
			var x: float = px + rng.randf_range(-2.2, 2.2)
			var z: float = pz + rng.randf_range(-2.2, 2.2)
			if terrain.get_trail_mask(x, z, 2.6) > 0.35:
				continue
			var y: float = terrain.get_height(x, z) - 0.05
			var sc: float = rng.randf_range(0.85, 1.45)
			var basis: Basis = Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
			var xf := Transform3D(basis, Vector3(x, y, z))

			if w.b > 0.45:
				if k == 0 and patch % 3 == 0:
					desert_shrubs.append(xf)
				elif patch % 2 == 0:
					pebbles.append(xf)
			elif w.g > 0.45:
				if k == 0 and patch % 3 == 0:
					tall_autumn_grass.append(xf)
				else:
					short_autumn_grass.append(xf)
				if k == 0 and patch % 4 == 0:
					flowers_b.append(xf)
				elif k == 0 and patch % 8 == 0:
					bushes.append(xf)
			else:
				if k == 0 and patch % 4 == 0:
					tall_green_grass.append(xf)
				else:
					short_green_grass.append(xf)
				if k == 0:
					if z < -48.0 and patch % 3 == 0:
						mushrooms.append(xf)
					elif patch % 4 == 0:
						flowers_a.append(xf)
					elif patch % 3 == 0:
						clovers.append(xf)
					elif patch % 5 == 0:
						ferns.append(xf)
					elif patch % 9 == 0:
						bushes.append(xf)

	terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Short.gltf", short_green_grass, Color(0.56, 0.94, 0.24))
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Tall.gltf", tall_green_grass, Color(0.48, 0.86, 0.22))
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Short.gltf", short_autumn_grass, Color(0.98, 0.76, 0.22))
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Tall.gltf", tall_autumn_grass, Color(0.96, 0.58, 0.16))
	terrain.scatter_multimesh("res://assets/models/nature/Plant_7_Big.gltf", desert_shrubs, Color(0.86, 0.34, 0.14))
	terrain.scatter_multimesh("res://assets/models/nature/Flower_3_Group.gltf", flowers_a)
	terrain.scatter_multimesh("res://assets/models/nature/Flower_4_Group.gltf", flowers_b)
	terrain.scatter_multimesh("res://assets/models/nature/Clover_1.gltf", clovers)
	terrain.scatter_multimesh("res://assets/models/nature/Fern_1.gltf", ferns)
	terrain.scatter_multimesh("res://assets/models/nature/Bush_Common_Flowers.gltf", bushes)
	terrain.scatter_multimesh("res://assets/models/nature/Mushroom_Common.gltf", mushrooms)
	terrain.scatter_multimesh("res://assets/models/nature/Pebble_Round_2.gltf", pebbles)


func _setup_ambient_world_particles() -> void:
	_ambient_motes = GPUParticles3D.new()
	_ambient_motes.name = "AmbientWorldMotes"
	_ambient_motes.amount = 90
	_ambient_motes.lifetime = 5.5
	_ambient_motes.visibility_aabb = AABB(Vector3(-25, -8, -25), Vector3(50, 16, 50))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(18.0, 4.5, 18.0)
	proc.direction = Vector3(0.6, 0.15, 0.25)
	proc.spread = 45.0
	proc.initial_velocity_min = 0.45
	proc.initial_velocity_max = 1.1
	proc.gravity = Vector3(0.0, -0.06, 0.0)
	proc.scale_min = 0.65
	proc.scale_max = 1.4
	_ambient_motes.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.94, 0.56, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.88, 0.42)
	mat.emission_energy_multiplier = 2.2
	quad.material = mat
	_ambient_motes.draw_pass_1 = quad
	add_child(_ambient_motes)


func _make_smoke_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 3.8
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.22
	proc.direction = Vector3(0.2, 1.0, 0.1)
	proc.spread = 15.0
	proc.initial_velocity_min = 0.9
	proc.initial_velocity_max = 1.5
	proc.gravity = Vector3(0.15, 0.1, 0.0)
	proc.scale_min = 0.8
	proc.scale_max = 2.2
	p.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.86, 0.86, 0.88, 0.32)
	quad.material = mat
	p.draw_pass_1 = quad
	return p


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
	light.light_color = Color(1.0, 0.68, 0.28)
	light.light_energy = 2.25
	light.omni_range = 11.0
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
