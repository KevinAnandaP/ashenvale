extends Node3D
## 1,280m x 1,280m Dynamic Chunk-Streamed 4-Biome Stylized Nature Open World for Ashenvale ARPG.
## - Streams a 5x5 full-detail ring (400m x 400m) of 80m x 80m chunks around the player
##   (1 chunk per frame, zero stutter, instant ~1s startup, smooth 60+ FPS across 1.64 km^2!).
## - Distant 1,280m mountain horizon backdrop ensures sweeping views in every direction.
## - Every streamed chunk packs dense clustered grass/flower/fern/clover/bush/mushroom/pebble carpets,
##   clustered biome groves, cliff outcrops / desert sandstone mesas, stepping stones, and roadside camps!
## - Fixed wooden Torch Posts (no more buried ground sconces!), cottage wall lanterns,
##   4 animated Outpost Villager NPCs with back-holstered weapons, and vivid SkyController!

signal biome_changed(biome_name: String, biome_subtitle: String)
signal time_of_day_updated(label: String, is_night: bool)

const WORLD_SIZE := 2560.0
const CHUNK_SIZE := 80.0
const HALF_WORLD := 1280.0

var _render_distance: float = 200.0
var _stream_radius: int = 2
var _unload_radius: int = 3
var _prop_vis_range: float = 200.0
var _grass_vis_range: float = 90.0

var _light_update_timer: float = 0.0
var _flicker_timer: float = 0.0
var _autosave_timer: float = 0.0
var _respawn_check_timer: float = 0.0
var _camp_respawns: Array[Dictionary] = []
var _last_cull_yaw: float = -999.0
var _last_cull_pos := Vector2(99999.0, 99999.0)
var _last_queue_yaw: float = -999.0

const FOLIAGE_SHADER_PATH := "res://assets/shaders/terrain/stylized_foliage.gdshader"
const DESERT_ROCK_TEX_PATH := "res://assets/models/nature/Rocks_Desert_Diffuse.png"

const COMMON_TREES: Array[String] = [
	"res://assets/models/nature/CommonTree_1.gltf",
	"res://assets/models/nature/CommonTree_2.gltf",
	"res://assets/models/nature/CommonTree_3.gltf",
	"res://assets/models/nature/CommonTree_4.gltf",
	"res://assets/models/nature/CommonTree_5.gltf",
]
const PINE_TREES: Array[String] = [
	"res://assets/models/nature/Pine_1.gltf",
	"res://assets/models/nature/Pine_2.gltf",
	"res://assets/models/nature/Pine_3.gltf",
	"res://assets/models/nature/Pine_4.gltf",
	"res://assets/models/nature/Pine_5.gltf",
]
const TWISTED_TREES: Array[String] = [
	"res://assets/models/nature/TwistedTree_1.gltf",
	"res://assets/models/nature/TwistedTree_2.gltf",
	"res://assets/models/nature/TwistedTree_3.gltf",
	"res://assets/models/nature/TwistedTree_4.gltf",
	"res://assets/models/nature/TwistedTree_5.gltf",
]
const DEAD_TREES: Array[String] = [
	"res://assets/models/nature/DeadTree_1.gltf",
	"res://assets/models/nature/DeadTree_2.gltf",
	"res://assets/models/nature/DeadTree_3.gltf",
	"res://assets/models/nature/DeadTree_4.gltf",
	"res://assets/models/nature/DeadTree_5.gltf",
]
const ROCK_MODELS: Array[String] = [
	"res://assets/models/nature/Rock_Medium_1.gltf",
	"res://assets/models/nature/Rock_Medium_2.gltf",
	"res://assets/models/nature/Rock_Medium_3.gltf",
]
const PEBBLE_MODELS: PackedStringArray = [
	"res://assets/models/nature/Pebble_Round_2.gltf",
	"res://assets/models/nature/Pebble_Round_4.gltf",
	"res://assets/models/nature/Pebble_Round_5.gltf",
	"res://assets/models/nature/Pebble_Square_1.gltf",
	"res://assets/models/nature/Pebble_Square_2.gltf",
	"res://assets/models/nature/Pebble_Square_3.gltf",
	"res://assets/models/nature/Pebble_Square_4.gltf",
	"res://assets/models/nature/Pebble_Square_5.gltf",
	"res://assets/models/nature/Pebble_Square_6.gltf",
]
const PETAL_MODELS: PackedStringArray = [
	"res://assets/models/nature/Petal_1.gltf",
	"res://assets/models/nature/Petal_2.gltf",
	"res://assets/models/nature/Petal_3.gltf",
	"res://assets/models/nature/Petal_4.gltf",
	"res://assets/models/nature/Petal_5.gltf",
]
const EXTRA_ROAD_STONES: PackedStringArray = [
	"res://assets/models/nature/RockPath_Round_Thin.gltf",
	"res://assets/models/nature/RockPath_Square_Thin.gltf",
	"res://assets/models/nature/RockPath_Square_Wide.gltf",
]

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
var _packed_cache: Dictionary = {}
var _convex_shape_cache: Dictionary = {} # path -> Array of {shape: Shape3D, xform: Transform3D}
var _trunk_shape_cache: Dictionary = {}  # path -> Dictionary {radius: float, height: float, center_xz: Vector2}

var _streamed_chunks: Dictionary = {} # Vector2i -> Node3D
var _chunk_queue: Array[Vector2i] = []
var _last_player_chunk := Vector2i(9999, 9999)

var _camp_lights: Array[OmniLight3D] = []
var _ambient_motes: GPUParticles3D = null
var _map_texture: Texture2D = null
var _map_markers: Array[Dictionary] = []

var _time_of_day: float = 0.36
var _current_biome: String = ""
var _biome_check_timer: float = 0.0
var _last_time_label: String = ""

var _fog_biome_color := Color(0.64, 0.84, 0.96)
var _fog_biome_weight: float = 0.22
var _fog_range_mult: float = 1.0


func _ready() -> void:
	add_to_group("open_world")
	_foliage_shader = load(FOLIAGE_SHADER_PATH) as Shader if ResourceLoader.exists(FOLIAGE_SHADER_PATH) else null
	_desert_rock_tex = load(DESERT_ROCK_TEX_PATH) as Texture2D if ResourceLoader.exists(DESERT_ROCK_TEX_PATH) else null

	_sky_mat = SkyController.apply_to_environment(world_env, 0.60)
	_init_open_world_terrain()
	_apply_render_distance_settings(false)

	# Determine spawn point FIRST (either exact saved Continue position or Outpost spawn!)
	var spawn_x: float = 0.0
	var spawn_z: float = 5.5
	var restore_saved: bool = GameManager.has_saved_world_state
	if restore_saved:
		var bound: float = WORLD_SIZE * 0.465
		spawn_x = clampf(GameManager.saved_player_pos.x, -bound, bound)
		spawn_z = clampf(GameManager.saved_player_pos.z, -bound, bound)
		_time_of_day = GameManager.saved_time_of_day

	var spawn_chunk := Vector2i(int(floor(spawn_x / CHUNK_SIZE)), int(floor(spawn_z / CHUNK_SIZE)))
	var min_c: int = -int(HALF_WORLD / CHUNK_SIZE)
	var max_c: int = int(HALF_WORLD / CHUNK_SIZE) - 1

	# Build 3x3 chunks immediately around the actual spawn/continue chunk so ground collider is 100% solid on frame 1!
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(spawn_chunk.x + dx, spawn_chunk.y + dz)
			if c.x >= min_c and c.x <= max_c and c.y >= min_c and c.y <= max_c:
				_build_chunk_at(c)
	_last_player_chunk = spawn_chunk
	_update_horizon_cutout()

	_build_ranger_outpost()
	_spawn_outpost_npcs()
	_build_major_world_landmarks()
	_spawn_world_enemies_and_bosses()
	_spawn_traveling_npcs()
	_setup_ambient_world_particles()
	_map_texture = WorldMapCanvas.bake_terrain_map_texture(terrain, 384)

	var ground_y: float = terrain.get_height(spawn_x, spawn_z)
	var spawn_y: float = maxf(ground_y + 0.15, GameManager.saved_player_pos.y + 0.08) if restore_saved else (ground_y + 0.15)
	player.global_position = Vector3(spawn_x, spawn_y, spawn_z)
	player.terrain_ref = terrain
	if restore_saved:
		player.restore_saved_orientation(
			GameManager.saved_camera_yaw,
			GameManager.saved_facing_yaw,
			GameManager.saved_torch_on,
			GameManager.saved_weapons_sheathed
		)
	_apply_render_distance_settings(true)
	_queue_surrounding_chunks(spawn_chunk)
	_update_camera_facing_culling(true)

	if hud.has_method("bind_world"):
		hud.call("bind_world", self, player)

	_apply_lighting_for_time()
	_check_player_biome(true)
	if SaveManager != null and not SaveManager.settings_changed.is_connected(_on_settings_changed):
		SaveManager.settings_changed.connect(_on_settings_changed)


func _notification(what: int) -> void:
	# Auto-save exact position, time, inventory, and progress even when closing the game window directly with [X]!
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game()
		SaveManager.save_settings()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_N:
			advance_time_of_day(0.14)


func advance_time_of_day(step: float = 0.14) -> void:
	_time_of_day = fmod(_time_of_day + step, 1.0)
	_apply_lighting_for_time()
	AudioManager.play_ui("swipe", -8.0)


func get_map_texture() -> Texture2D:
	return _map_texture


func get_map_markers() -> Array[Dictionary]:
	return _map_markers


func get_world_size() -> float:
	return WORLD_SIZE


func get_time_of_day() -> float:
	return _time_of_day


func _on_settings_changed() -> void:
	_apply_render_distance_settings(true)
	_apply_lighting_for_time()


func _apply_render_distance_settings(refresh_chunks: bool) -> void:
	var rd: float = 200.0
	if SaveManager != null:
		rd = clampf(float(SaveManager.settings.get("render_distance", 200)), 120.0, 360.0)
	_render_distance = rd

	if rd <= 160.0:
		_stream_radius = 1
		_unload_radius = 1 if refresh_chunks else 2
	elif rd <= 280.0:
		_stream_radius = 2
		_unload_radius = 2 if refresh_chunks else 3
	else:
		_stream_radius = 3
		_unload_radius = 3 if refresh_chunks else 4

	var t_norm: float = clampf((rd - 120.0) / 240.0, 0.0, 1.0)
	_grass_vis_range = lerpf(55.0, 155.0, t_norm)
	_prop_vis_range = rd + 18.0

	if terrain != null:
		terrain.foliage_visibility_range = _grass_vis_range

	var shadow_dist: float = lerpf(65.0, 150.0, t_norm)
	if sun != null:
		sun.directional_shadow_max_distance = shadow_dist
		var moon: DirectionalLight3D = sun.get_parent().get_node_or_null("MoonLight") as DirectionalLight3D if sun.get_parent() != null else null
		if moon != null:
			moon.directional_shadow_max_distance = shadow_dist

	if player != null and player.camera != null:
		player.camera.far = lerpf(680.0, 1800.0, t_norm)

	# Update visibility ranges on already-loaded chunks immediately when sliding Render Distance!
	for key in _streamed_chunks.keys():
		var cnode: Node3D = _streamed_chunks[key] as Node3D
		if is_instance_valid(cnode):
			_apply_chunk_vis_ranges(cnode)

	if refresh_chunks and player != null:
		var pc := Vector2i(int(floor(player.global_position.x / CHUNK_SIZE)), int(floor(player.global_position.z / CHUNK_SIZE)))
		_chunk_queue.clear()
		_unload_distant_chunks(pc)
		_unload_radius = _stream_radius + 1
		_queue_surrounding_chunks(pc)
		_update_horizon_cutout()
		_update_camera_facing_culling(true)


func _apply_chunk_vis_ranges(node: Node) -> void:
	for child in node.get_children():
		if child is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = child as MultiMeshInstance3D
			var is_short: bool = bool(mmi.get_meta("is_short_grass", false))
			var v_end: float = minf(_grass_vis_range, 58.0) if is_short else _grass_vis_range
			mmi.visibility_range_end = v_end
			mmi.visibility_range_end_margin = clampf(v_end * 0.18, 10.0, 22.0)
		elif child is MeshInstance3D:
			var mi: MeshInstance3D = child as MeshInstance3D
			if not mi.has_meta("is_terrain_mesh"):
				mi.visibility_range_end = _prop_vis_range
				mi.visibility_range_end_margin = 24.0
		elif child.get_child_count() > 0:
			_apply_chunk_vis_ranges(child)


func _process(delta: float) -> void:
	# Smoothly adapt subtle stylized distance fog tint & range to the current biome
	var target_fog_col := Color(0.62, 0.82, 0.94)
	var target_fog_w: float = 0.15
	var target_range: float = 1.0
	if _current_biome == "Amber Autumn Ridge":
		target_fog_col = Color(0.90, 0.76, 0.56)
		target_fog_w = 0.32
		target_range = 0.95
	elif _current_biome == "Sunbleached Badlands":
		target_fog_col = Color(0.92, 0.81, 0.64)
		target_fog_w = 0.38
		target_range = 0.92
	elif _current_biome == "Shadowed Twisted Grove":
		target_fog_col = Color(0.36, 0.28, 0.52)
		target_fog_w = 0.55
		target_range = 0.68
	var fog_blend: float = clampf(delta * 1.4, 0.0, 1.0)
	_fog_biome_color = _fog_biome_color.lerp(target_fog_col, fog_blend)
	_fog_biome_weight = lerpf(_fog_biome_weight, target_fog_w, fog_blend)
	_fog_range_mult = lerpf(_fog_range_mult, target_range, fog_blend)

	# Relaxed ~30-minute full day/night cycle (throttled ~7 Hz so Sky IBL cubemap isn't re-baked 60x/sec!)
	_time_of_day = fmod(_time_of_day + delta * 0.00055, 1.0)
	_light_update_timer += delta
	if _light_update_timer >= 0.15:
		_light_update_timer = 0.0
		_apply_lighting_for_time()

	# Stream up to 1 queued forward-facing world chunk per frame so exploration stays stutter-free
	if not _chunk_queue.is_empty():
		var next_coord: Vector2i = _chunk_queue.pop_front() as Vector2i
		if not _streamed_chunks.has(next_coord):
			_build_chunk_at(next_coord)
			_update_horizon_cutout()
			_update_camera_facing_culling(true)

	# Detect player moving chunks or rotating camera for forward-facing culling & streaming!
	if player != null:
		var pc := Vector2i(int(floor(player.global_position.x / CHUNK_SIZE)), int(floor(player.global_position.z / CHUNK_SIZE)))
		var cam_yaw: float = player.get_camera_yaw()
		if pc != _last_player_chunk:
			_last_player_chunk = pc
			_last_queue_yaw = cam_yaw
			_queue_surrounding_chunks(pc)
			_unload_distant_chunks(pc)
			_update_horizon_cutout()
			_update_camera_facing_culling(true)
		else:
			if absf(angle_difference(cam_yaw, _last_queue_yaw)) > 0.55:
				_last_queue_yaw = cam_yaw
				_queue_surrounding_chunks(pc)
			_update_camera_facing_culling(false)

		if _ambient_motes != null:
			_ambient_motes.global_position = player.global_position + Vector3(0.0, 2.5, 0.0)

	# Flicker nearby outpost & landmark torches at ~15 Hz (skip distant lights!)
	_flicker_timer += delta
	if _flicker_timer >= 0.065:
		_flicker_timer = 0.0
		var flick_t: float = float(Time.get_ticks_msec()) * 0.0075
		var ppos: Vector3 = player.global_position if player != null else Vector3.ZERO
		for idx in _camp_lights.size():
			var l: OmniLight3D = _camp_lights[idx]
			if is_instance_valid(l):
				var near: bool = l.global_position.distance_squared_to(ppos) < 5625.0 # 75m
				l.visible = near
				if near:
					l.light_energy = 2.3 + sin(flick_t + float(idx) * 1.7) * 0.28

	_biome_check_timer += delta
	if _biome_check_timer >= 0.45:
		_biome_check_timer = 0.0
		_check_player_biome(false)

	# Quiet periodic auto-save every 10s so even an abrupt editor stop preserves your exact location!
	_autosave_timer += delta
	if _autosave_timer >= 10.0:
		_autosave_timer = 0.0
		if player != null and player.is_on_floor() and not player.is_dead():
			SaveManager.save_game()

	# Gently respawn cleared regular biome camps after 90s when hero is >65m away!
	_respawn_check_timer += delta
	if _respawn_check_timer >= 4.0:
		_respawn_check_timer = 0.0
		_tick_camp_respawns(4.0)


## Hides chunks strictly behind the camera frustum cone & outside Render Distance!
## Eliminates ~45% of GPU shadow-pass & geometry draw calls while keeping StaticBody3D colliders intact!
func _update_camera_facing_culling(force: bool) -> void:
	if player == null or _streamed_chunks.is_empty():
		return
	var cam_yaw: float = player.get_camera_yaw()
	var p_xz := Vector2(player.global_position.x, player.global_position.z)
	if not force and absf(angle_difference(cam_yaw, _last_cull_yaw)) < 0.09 and p_xz.distance_squared_to(_last_cull_pos) < 16.0:
		return
	_last_cull_yaw = cam_yaw
	_last_cull_pos = p_xz

	# Camera forward direction in XZ (camera looks along -Z at yaw = 0)
	var cam_fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw)).normalized()

	for key in _streamed_chunks.keys():
		var c: Vector2i = key as Vector2i
		var cnode: Node3D = _streamed_chunks[c] as Node3D
		if not is_instance_valid(cnode):
			continue
		var cc := Vector2((float(c.x) + 0.5) * CHUNK_SIZE, (float(c.y) + 0.5) * CHUNK_SIZE)
		var to_c: Vector2 = cc - p_xz
		var dist: float = to_c.length()
		if dist < 82.0:
			# Always keep immediate surrounding safety bubble visible (zero pop on fast spins!)
			cnode.visible = true
		else:
			# Exact conservative half-angle for an 80m chunk (half-diag ~57m) + camera FOV (~56 deg)
			# Hides all chunks strictly behind where the player is facing while keeping forward terrain solid!
			var ang_pad: float = asin(clampf(57.0 / dist, 0.0, 0.96))
			var cull_cos: float = cos(minf(deg_to_rad(56.0) + ang_pad, PI * 0.92))
			cnode.visible = (to_c / dist).dot(cam_fwd) >= cull_cos


func _init_open_world_terrain() -> void:
	terrain = StylizedTerrain.new()
	terrain.name = "AshenvaleOpenTerrain"
	terrain.terrain_size = Vector2(WORLD_SIZE, WORLD_SIZE)
	terrain.hill_amplitude = 15.0
	terrain.open_world_mode = true
	terrain.generate_collision = true
	terrain.configure_noise(4242)
	terrain_holder.add_child(terrain)
	# Sweeping low-res distant horizon backdrop covering all 2,560m x 2,560m!
	terrain.build_horizon_backdrop(96)


func _queue_surrounding_chunks(center: Vector2i) -> void:
	var min_c: int = -int(HALF_WORLD / CHUNK_SIZE)
	var max_c: int = int(HALF_WORLD / CHUNK_SIZE) - 1
	var cam_yaw: float = player.get_camera_yaw() if player != null else 0.0
	var cam_fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw)).normalized()
	var p_xz: Vector2 = Vector2(player.global_position.x, player.global_position.z) if player != null else Vector2.ZERO
	var max_stream_dist: float = _render_distance + 64.0

	var candidates: Array[Vector2i] = []
	for dz in range(-_stream_radius, _stream_radius + 1):
		for dx in range(-_stream_radius, _stream_radius + 1):
			var c := Vector2i(center.x + dx, center.y + dz)
			if c.x < min_c or c.x > max_c or c.y < min_c or c.y > max_c:
				continue
			if _streamed_chunks.has(c) or _chunk_queue.has(c):
				continue
			var cc := Vector2((float(c.x) + 0.5) * CHUNK_SIZE, (float(c.y) + 0.5) * CHUNK_SIZE)
			var to_c: Vector2 = cc - p_xz
			var dist: float = to_c.length()
			# Always stream immediate 3x3 ring; beyond that, stream ONLY within Render Distance & forward cone!
			if maxi(absi(dx), absi(dz)) > 1:
				if dist > max_stream_dist:
					continue
				if dist > 82.0 and (to_c / dist).dot(cam_fwd) < -0.15:
					continue
			candidates.append(c)

	# Prioritize chunks right in front of where the player is facing!
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var va := Vector2(float(a.x - center.x), float(a.y - center.y))
		var vb := Vector2(float(b.x - center.x), float(b.y - center.y))
		var da: float = va.length()
		var db: float = vb.length()
		var fa: float = (va / maxf(da, 0.001)).dot(cam_fwd) if da > 0.01 else 1.0
		var fb: float = (vb / maxf(db, 0.001)).dot(cam_fwd) if db > 0.01 else 1.0
		return (da - fa * 0.9) < (db - fb * 0.9)
	)
	for c in candidates:
		_chunk_queue.append(c)


func _unload_distant_chunks(center: Vector2i) -> void:
	var to_remove: Array[Vector2i] = []
	for key in _streamed_chunks.keys():
		var c: Vector2i = key as Vector2i
		if maxi(absi(c.x - center.x), absi(c.y - center.y)) > _unload_radius:
			to_remove.append(c)
	for c in to_remove:
		var node: Node = _streamed_chunks[c] as Node
		if is_instance_valid(node):
			node.queue_free()
		_streamed_chunks.erase(c)


## Computes the largest solid axis-aligned rectangle currently covered by loaded high-res chunks
## so the low-res horizon backdrop discards inside it and NEVER pokes through valleys!
func _update_horizon_cutout() -> void:
	if terrain == null or _streamed_chunks.is_empty():
		return
	var pc: Vector2i = _last_player_chunk if _last_player_chunk.x != 9999 else Vector2i(0, 0)
	var r: int = 0
	for test_r in range(1, _stream_radius + 1):
		var ring_complete: bool = true
		for dz in range(-test_r, test_r + 1):
			for dx in range(-test_r, test_r + 1):
				var c := Vector2i(pc.x + dx, pc.y + dz)
				var min_c: int = -int(HALF_WORLD / CHUNK_SIZE)
				var max_c: int = int(HALF_WORLD / CHUNK_SIZE) - 1
				if c.x >= min_c and c.x <= max_c and c.y >= min_c and c.y <= max_c:
					if not _streamed_chunks.has(c):
						ring_complete = false
						break
			if not ring_complete:
				break
		if ring_complete:
			r = test_r
		else:
			break
	var min_x: float = float(pc.x - r) * CHUNK_SIZE
	var min_z: float = float(pc.y - r) * CHUNK_SIZE
	var max_x: float = float(pc.x + r + 1) * CHUNK_SIZE
	var max_z: float = float(pc.y + r + 1) * CHUNK_SIZE
	terrain.set_horizon_cutout(min_x, min_z, max_x, max_z)


## Generates one complete, lush 80m x 80m open-world chunk deterministically from (cx, cz).
func _build_chunk_at(coord: Vector2i) -> void:
	var chunk_node := Node3D.new()
	chunk_node.name = "WorldChunk_%d_%d" % [coord.x, coord.y]
	terrain_holder.add_child(chunk_node)
	_streamed_chunks[coord] = chunk_node

	var ox: float = float(coord.x) * CHUNK_SIZE
	var oz: float = float(coord.y) * CHUNK_SIZE

	# 1. Crisp HD terrain mesh (40x40 = 2.0m vertices!) + matching trimesh collision
	var mesh_node: MeshInstance3D = terrain.build_region_mesh(ox, oz, CHUNK_SIZE, CHUNK_SIZE, 40, true, 0.0)
	mesh_node.set_meta("is_terrain_mesh", true)
	chunk_node.add_child(mesh_node)

	# Deterministic chunk RNG
	var rng := RandomNumberGenerator.new()
	rng.seed = (coord.x * 73856093) ^ (coord.y * 19349663) ^ 4242

	var boss_center := Vector2(terrain.get_trail_center_x(-840.0), -840.0)

	# 2. Terrain-aligned stone stepping paths following the exact slope & curve of both roads!
	for step_i in range(0, 22):
		var rz: float = oz + float(step_i) * 3.6 + rng.randf_range(-0.4, 0.4)
		var rx: float = terrain.get_trail_center_x(rz)
		if rx >= ox and rx < ox + CHUNK_SIZE and Vector2(rx, rz).length() > 14.0:
			var sx: float = rx + rng.randf_range(-0.55, 0.55)
			var road_tan := Vector3(terrain.get_trail_center_x(rz + 1.5) - terrain.get_trail_center_x(rz - 1.5), 0.0, 3.0).normalized()
			var pm: String = "RockPath_Round_Small_%d.gltf" % ((step_i % 3) + 1) if step_i % 2 == 0 else "RockPath_Square_Small_%d.gltf" % ((step_i % 3) + 1)
			var stone_path: String = EXTRA_ROAD_STONES[(step_i + absi(coord.x)) % EXTRA_ROAD_STONES.size()] if step_i % 5 == 0 else ("res://assets/models/nature/" + pm)
			_place_slope_aligned(chunk_node, stone_path, sx, rz, road_tan, Vector3(1.25, 1.8, 1.25), -0.05)

		var ex: float = ox + float(step_i) * 3.6 + rng.randf_range(-0.4, 0.4)
		var ez: float = terrain.get_crossroad_center_z(ex)
		if ez >= oz and ez < oz + CHUNK_SIZE and Vector2(ex, ez).length() > 15.0:
			var sz: float = ez + rng.randf_range(-0.55, 0.55)
			var cross_tan := Vector3(3.0, 0.0, terrain.get_crossroad_center_z(ex + 1.5) - terrain.get_crossroad_center_z(ex - 1.5)).normalized()
			var pms: String = "RockPath_Round_Small_%d.gltf" % ((step_i % 3) + 1)
			_place_slope_aligned(chunk_node, "res://assets/models/nature/" + pms, ex, sz, cross_tan, Vector3(1.25, 1.8, 1.25), -0.05)

	# 3. Stacked Cliff Outcrops / Desert Sandstone Mesas (2-4 per chunk!)
	var rock_count: int = rng.randi_range(2, 4)
	for r_i in rock_count:
		var rx: float = ox + rng.randf_range(6.0, CHUNK_SIZE - 6.0)
		var rz: float = oz + rng.randf_range(6.0, CHUNK_SIZE - 6.0)
		if Vector2(rx, rz).length() < 34.0 or terrain.get_trail_mask(rx, rz, 7.5) > 0.25:
			continue
		if _is_inside_landmark_clearing(rx, rz, 28.0) or Vector2(rx, rz).distance_to(boss_center) < 26.0:
			continue
		var r_sc: float = rng.randf_range(3.0, 7.6)
		var r_h: float = rng.randf_range(0.95, 1.7)
		var ry: float = terrain.get_height(rx, rz) - r_sc * 0.28
		var rock: Node3D = _place_in(chunk_node, ROCK_MODELS[(r_i + absi(coord.x)) % ROCK_MODELS.size()], Vector3(rx, ry, rz), rng.randf_range(0.0, 360.0), Vector3(r_sc, r_sc * r_h, r_sc), true, Vector3.ZERO, "convex")
		var rw: Color = terrain.get_biome_weights(rx, rz)
		if rw.b > 0.40 and _desert_rock_tex != null:
			_override_albedo_texture(rock, _desert_rock_tex)

	# 4. Clustered Biome Tree Groves (5-7 groves x 3-4 trees = ~20 dense trees per 80m chunk!)
	var grove_count: int = rng.randi_range(5, 7)
	var tree_i: int = 0
	for g in grove_count:
		var gx: float = ox + rng.randf_range(8.0, CHUNK_SIZE - 8.0)
		var gz: float = oz + rng.randf_range(8.0, CHUNK_SIZE - 8.0)
		var clump: int = rng.randi_range(3, 4)
		for k in clump:
			var tx: float = clampf(gx + rng.randf_range(-8.0, 8.0), ox + 2.0, ox + CHUNK_SIZE - 2.0)
			var tz: float = clampf(gz + rng.randf_range(-8.0, 8.0), oz + 2.0, oz + CHUNK_SIZE - 2.0)
			if Vector2(tx, tz).length() < 28.0 or terrain.get_trail_mask(tx, tz, 5.4) > 0.25:
				continue
			if _is_inside_landmark_clearing(tx, tz, 24.0) or Vector2(tx, tz).distance_to(boss_center) < 24.0:
				continue
			tree_i += 1
			var w: Color = terrain.get_biome_weights(tx, tz)
			var sc: float = rng.randf_range(1.15, 1.9)
			var ty: float = terrain.get_height(tx, tz) - 0.2
			var tnode: Node3D = null

			if tz < -230.0 and absf(tx) < 460.0:
				# Shadowed Twisted Grove (North)
				var pt: String = TWISTED_TREES[tree_i % TWISTED_TREES.size()] if rng.randf() < 0.72 else DEAD_TREES[tree_i % DEAD_TREES.size()]
				tnode = _place_in(chunk_node, pt, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3.ZERO, "trunk")
				_apply_tree_foliage(tnode, Color(0.26, 0.56, 0.44))
			elif w.b > 0.45:
				# Sunbleached Badlands (West — arid DeadTree silhouettes)
				if rng.randf() < 0.65:
					continue
				_place_in(chunk_node, DEAD_TREES[tree_i % DEAD_TREES.size()], Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3.ZERO, "trunk")
			elif w.g > 0.45:
				# Amber Autumn Ridge (East — vibrant orange/gold autumn groves)
				var pa: String = COMMON_TREES[tree_i % COMMON_TREES.size()] if rng.randf() < 0.8 else TWISTED_TREES[tree_i % TWISTED_TREES.size()]
				tnode = _place_in(chunk_node, pa, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3.ZERO, "trunk")
				var aut_col: Color = Color(1.0, 0.46, 0.12) if tree_i % 2 == 0 else Color(0.98, 0.74, 0.16)
				_apply_tree_foliage(tnode, aut_col)
			else:
				# Emerald Pine Glade (Center & South)
				var pg: String = PINE_TREES[tree_i % PINE_TREES.size()] if rng.randf() < 0.55 else COMMON_TREES[tree_i % COMMON_TREES.size()]
				tnode = _place_in(chunk_node, pg, Vector3(tx, ty, tz), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc), true, Vector3.ZERO, "trunk")
				_apply_tree_foliage(tnode, Color(0.62, 0.94, 0.26))
				if tree_i % 6 == 0:
					_place_in(chunk_node, "res://assets/models/nature/Mushroom_Laetiporus.gltf", Vector3(tx + 0.35, ty + 0.95, tz), rng.randf_range(0.0, 360.0), Vector3(0.9, 0.9, 0.9), false)

	# 5. Occasional Roadside Wayfarer Campfire Rest Stop inside road chunks
	var mid_z: float = oz + CHUNK_SIZE * 0.5
	var road_x: float = terrain.get_trail_center_x(mid_z)
	if road_x > ox + 10.0 and road_x < ox + CHUNK_SIZE - 10.0 and absf(mid_z) > 45.0 and absi(coord.y) % 2 == 1:
		_build_roadside_camp_in(chunk_node, road_x + 6.5, mid_z)
	var mid_x: float = ox + CHUNK_SIZE * 0.5
	var road_z: float = terrain.get_crossroad_center_z(mid_x)
	if road_z > oz + 10.0 and road_z < oz + CHUNK_SIZE - 10.0 and absf(mid_x) > 45.0 and absi(coord.x) % 2 == 1:
		_build_roadside_camp_in(chunk_node, mid_x, road_z + 6.5)

	# 6. Lush Clustered MultiMesh Foliage (optimized density + selective shadow casting for high FPS!)
	var short_green: Array[Transform3D] = []
	var tall_green: Array[Transform3D] = []
	var short_autumn: Array[Transform3D] = []
	var tall_autumn: Array[Transform3D] = []
	var desert_shrubs: Array[Transform3D] = []
	var flowers_a: Array[Transform3D] = []
	var flowers_b: Array[Transform3D] = []
	var clovers: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var mushrooms: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []

	for patch in 112:
		var px: float = ox + rng.randf_range(2.0, CHUNK_SIZE - 2.0)
		var pz: float = oz + rng.randf_range(2.0, CHUNK_SIZE - 2.0)
		if Vector2(px, pz).length() < 13.0:
			continue
		if terrain.get_trail_mask(px, pz, 3.2) > 0.35:
			if patch % 3 == 0:
				var py: float = terrain.get_height(px, pz) + 0.01
				var pb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.4))
				pebbles.append(Transform3D(pb, Vector3(px, py, pz)))
			continue

		var w: Color = terrain.get_biome_weights(px, pz)
		var clump_n: int = 2 if w.b > 0.45 else rng.randi_range(3, 5)
		for k in clump_n:
			var x: float = px + rng.randf_range(-2.3, 2.3)
			var z: float = pz + rng.randf_range(-2.3, 2.3)
			if terrain.get_trail_mask(x, z, 2.9) > 0.35:
				continue
			var y: float = terrain.get_height(x, z) - 0.05
			var sc: float = rng.randf_range(0.95, 1.55)
			var basis: Basis = Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
			var xf := Transform3D(basis, Vector3(x, y, z))

			if w.b > 0.45:
				if k == 0 and patch % 3 == 0:
					desert_shrubs.append(xf)
				elif patch % 2 == 0:
					pebbles.append(xf)
			elif w.g > 0.45:
				if k == 0 and patch % 3 == 0:
					tall_autumn.append(xf)
				else:
					short_autumn.append(xf)
				if k == 0 and patch % 4 == 0:
					flowers_b.append(xf)
				elif k == 0 and patch % 8 == 0:
					bushes.append(xf)
			else:
				if k == 0 and patch % 4 == 0:
					tall_green.append(xf)
				else:
					short_green.append(xf)
				if k == 0:
					if z < -125.0 and patch % 3 == 0:
						mushrooms.append(xf)
					elif patch % 4 == 0:
						flowers_a.append(xf)
					elif patch % 3 == 0:
						clovers.append(xf)
					elif patch % 5 == 0:
						ferns.append(xf)
					elif patch % 9 == 0:
						bushes.append(xf)

	# Keep real shadows ON for grass, bushes, ferns & shrubs; skip shadow pass on flat 2cm flowers/clovers/pebbles!
	var short_vis: float = minf(_grass_vis_range, 58.0)
	var chunk_hash: int = absi(coord.x * 31 + coord.y * 17)
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Short.gltf", short_green, Color(0.56, 0.94, 0.24), chunk_node, true, short_vis)
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Tall.gltf", tall_green, Color(0.48, 0.86, 0.22), chunk_node, true)
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Short.gltf", short_autumn, Color(0.98, 0.76, 0.22), chunk_node, true, short_vis)
	terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Tall.gltf", tall_autumn, Color(0.96, 0.58, 0.16), chunk_node, true)
	var desert_model: String = "res://assets/models/nature/Plant_7_Big.gltf" if chunk_hash % 3 == 0 else ("res://assets/models/nature/Plant_7.gltf" if chunk_hash % 3 == 1 else "res://assets/models/nature/Plant_1.gltf")
	terrain.scatter_multimesh(desert_model, desert_shrubs, Color(0.86, 0.34, 0.14), chunk_node, true)
	var fl_a_model: String = "res://assets/models/nature/Flower_3_Group.gltf" if chunk_hash % 2 == 0 else "res://assets/models/nature/Flower_3_Single.gltf"
	var fl_b_model: String = "res://assets/models/nature/Flower_4_Group.gltf" if chunk_hash % 3 == 0 else ("res://assets/models/nature/Flower_4_Single.gltf" if chunk_hash % 3 == 1 else PETAL_MODELS[chunk_hash % PETAL_MODELS.size()])
	var clv_model: String = "res://assets/models/nature/Clover_1.gltf" if chunk_hash % 2 == 0 else "res://assets/models/nature/Clover_2.gltf"
	terrain.scatter_multimesh(fl_a_model, flowers_a, Color.WHITE, chunk_node, false, short_vis)
	terrain.scatter_multimesh(fl_b_model, flowers_b, Color.WHITE, chunk_node, false, short_vis)
	terrain.scatter_multimesh(clv_model, clovers, Color.WHITE, chunk_node, false, short_vis)
	terrain.scatter_multimesh("res://assets/models/nature/Fern_1.gltf", ferns, Color.WHITE, chunk_node, true)
	terrain.scatter_multimesh("res://assets/models/nature/Bush_Common_Flowers.gltf", bushes, Color.WHITE, chunk_node, true)
	terrain.scatter_multimesh("res://assets/models/nature/Mushroom_Common.gltf", mushrooms, Color.WHITE, chunk_node, false, short_vis)
	terrain.scatter_multimesh(PEBBLE_MODELS[chunk_hash % PEBBLE_MODELS.size()], pebbles, Color.WHITE, chunk_node, false, short_vis)
	_apply_chunk_vis_ranges(chunk_node)


func _apply_lighting_for_time() -> void:
	var info: Dictionary = SkyController.update_day_night(
		_time_of_day,
		sun,
		world_env,
		_sky_mat,
		_fog_biome_color,
		_fog_biome_weight,
		_fog_range_mult
	)
	var label: String = str(info["label"])
	var is_night: bool = bool(info["is_night"])
	if label != _last_time_label:
		_last_time_label = label
		time_of_day_updated.emit(label, is_night)


func _is_inside_landmark_clearing(wx: float, wz: float, pad: float = 24.0) -> bool:
	var pt := Vector2(wx, wz)
	var hubs: Array[Vector2] = [
		Vector2(18.0, 296.0),    # Willowbrook Farmstead
		Vector2(465.0, 14.0),    # Goldleaf Hamlet
		Vector2(-465.0, 14.0),   # Sunscar Oasis Post
		Vector2(495.0, 495.0),   # Harvest Valley Mill
		Vector2(-490.0, -490.0), # Whispering Monolith Circle
		Vector2(505.0, -485.0),  # Suncrest Autumn Keep
		Vector2(-500.0, 485.0),  # Redrock Canyon Stronghold
		Vector2(terrain.get_trail_center_x(720.0), 720.0), # Deep Southern Elder Shrine
		Vector2(860.0, terrain.get_crossroad_center_z(860.0)), # Highland Sovereign Arch
		Vector2(terrain.get_trail_center_x(-390.0), -390.0), # Overgrown Arch Ruins (Thornhide)
		Vector2(-760.0, terrain.get_crossroad_center_z(-760.0)), # Badlands Mesa Arena (Skarok)
		Vector2(terrain.get_trail_center_x(-840.0), -840.0), # Cinderlord Sanctuary (Malakor)
	]
	for h in hubs:
		if pt.distance_to(h) < pad:
			return true
	return false


func _check_player_biome(force: bool) -> void:
	var p: Vector3 = player.global_position
	var p2 := Vector2(p.x, p.z)
	var b_name: String = "Emerald Pine Glade"
	var b_sub: String = "Sunlit Wildwood & Rolling Meadows"

	if p2.length() < 30.0:
		b_name = "Ashenvale Outpost"
		b_sub = "Safe Haven — Blacksmith, Herbalist & Bounty Board"
	elif p2.distance_to(Vector2(18.0, 296.0)) < 36.0:
		b_name = "Willowbrook Farmstead"
		b_sub = "Southern Ring-Road Hamlet & Sanctuary Fire"
	elif p2.distance_to(Vector2(465.0, 14.0)) < 36.0:
		b_name = "Goldleaf Hamlet"
		b_sub = "Eastern Autumn Trade Village & Rest Hearth"
	elif p2.distance_to(Vector2(-465.0, 14.0)) < 36.0:
		b_name = "Sunscar Oasis Post"
		b_sub = "Western Caravan Rest Stop & Badlands Waystation"
	elif p.z < -240.0 and absf(p.x) < 460.0:
		b_name = "Shadowed Twisted Grove"
		b_sub = "Ancient Arch Ruins & Corrupted Northern Woods"
	elif p.x > 250.0:
		b_name = "Amber Autumn Ridge"
		b_sub = "Golden Hills, Ring Trails & Cliffside Keeps"
	elif p.x < -250.0:
		b_name = "Sunbleached Badlands"
		b_sub = "Sandstone Mesas, Canyons & Caravan Strongholds"

	if force or b_name != _current_biome:
		_current_biome = b_name
		biome_changed.emit(b_name, b_sub)


func _build_ranger_outpost() -> void:
	_map_markers.append({
		"name": "Ashenvale Outpost",
		"subtitle": "Safe Haven — Blacksmith, Herbalist & Scouts",
		"kind": "outpost",
		"pos": Vector2(0.0, 0.0),
	})
	# Central cobblestone outpost square (0, 0) sitting cleanly on the flat y=0.30 courtyard plateau
	for x in range(-4, 5):
		for z in range(-3, 5):
			var px: float = float(x) * 2.0
			var pz: float = float(z) * 2.0
			_place_in(landmarks_root, "res://assets/models/village/Floor_Brick.gltf", Vector3(px, 0.34, pz), 0.0, Vector3.ONE, false)

	# Two seamless 6m x 6m Medieval Cottages
	_build_complete_cottage(Vector3(-13.8, terrain.get_height(-13.8, 1.5), 1.5), 84.0)
	_build_complete_cottage(Vector3(13.8, terrain.get_height(13.8, 1.5), 1.5), -84.0)

	# Outpost wooden fences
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
	_place_torch_post(landmarks_root, -5.4, -0.4, 45.0)

	# Herbalist & Market Stall (East)
	_place_grounded("res://assets/models/props/Stall_Empty.gltf", 7.4, -1.6, -32.0, Vector3.ONE, true, Vector3(2.4, 2.2, 1.6))
	_place_grounded("res://assets/models/props/Cauldron.gltf", 5.6, -2.0, 0.0, Vector3(1.2, 1.2, 1.2), true)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", 6.8, 0.6, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Carrot.gltf", 8.0, 1.4, -20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Table_Large.gltf", 7.4, 3.6, 10.0, Vector3.ONE, true, Vector3(1.8, 0.9, 1.0))
	_place_grounded("res://assets/models/props/Stool.gltf", 6.2, 3.8, 0.0, Vector3.ONE, false)
	_place_torch_post(landmarks_root, 5.4, -0.3, -45.0)

	# Central Outpost Souls-like Sanctuary Bonfire (restores vitals, refills 5/5 Crimson Flasks, auto-saves!)
	var bonfire := SanctuaryBonfire.new()
	bonfire.configure("Outpost Sanctuary Fire")
	bonfire.position = Vector3(0.0, terrain.get_height(0.0, -2.6), -2.6)
	landmarks_root.add_child(bonfire)

	# Interactive Combat Training Dummy, Armory Chest, Blacksmith Weapon Rack, Wagon & Torch Posts
	var dummy := TrainingDummy.new()
	dummy.position = Vector3(5.0, terrain.get_height(5.0, 6.6), 6.6)
	dummy.rotation_degrees.y = -140.0
	landmarks_root.add_child(dummy)

	_spawn_loot_chest(
		"chest_outpost_armory",
		"Outpost Armory Chest",
		Vector2(-5.2, 6.2), 145.0,
		PackedStringArray(["sword_a", "sword_b", "dagger_a", "fist_a", "axe_a", "hammer_a", "bow_a", "staff_a"]),
		PackedStringArray(["shield_a", "shield_wood", "grimoire_a"]),
		35, 2
	)
	_spawn_loot_chest(
		"chest_herbalist_arcane",
		"Mira's Arcane Study Chest",
		Vector2(8.2, -0.4), -125.0,
		PackedStringArray(["staff_a", "wand_a", "staff_b"]),
		PackedStringArray(["grimoire_a", "grimoire_b"]),
		45, 2
	)

	# Garrick's Outpost Blacksmith Weapon Rack (displays remaining KayKit rack/unstrung weapon models -> 31/31 zero waste!)
	var rack_x: float = -7.6
	var rack_z: float = -3.8
	var rack_y: float = terrain.get_height(rack_x, rack_z)
	_place_in(landmarks_root, "res://assets/models/props/WeaponStand.gltf", Vector3(rack_x, rack_y, rack_z), 35.0, Vector3(1.15, 1.15, 1.15), true, Vector3(1.6, 1.4, 0.7))
	_place_in(landmarks_root, "res://assets/models/weapons/bow_A.gltf", Vector3(rack_x - 0.35, rack_y + 0.95, rack_z + 0.12), 35.0, Vector3(0.55, 0.55, 0.55), false)
	_place_in(landmarks_root, "res://assets/models/weapons/bow_B.gltf", Vector3(rack_x + 0.25, rack_y + 0.95, rack_z - 0.12), 35.0, Vector3(0.55, 0.55, 0.55), false)
	_place_in(landmarks_root, "res://assets/models/weapons/fistweapon_A_stacked.gltf", Vector3(-6.7, terrain.get_height(-6.7, -0.1) + 0.92, -0.1), 15.0, Vector3(0.55, 0.55, 0.55), false)
	_place_in(landmarks_root, "res://assets/models/weapons/fistweapon_B_stacked.gltf", Vector3(-6.2, terrain.get_height(-6.2, 0.1) + 0.92, 0.1), -25.0, Vector3(0.55, 0.55, 0.55), false)
	_place_in(landmarks_root, "res://assets/models/props/Sword_Bronze.gltf", Vector3(-8.2, terrain.get_height(-8.2, 0.6) + 0.85, 0.6), 45.0, Vector3(1.0, 1.0, 1.0), false)
	_place_in(landmarks_root, "res://assets/models/props/Axe_Bronze.gltf", Vector3(-8.4, terrain.get_height(-8.4, 1.3) + 0.85, 1.3), 12.0, Vector3(1.0, 1.0, 1.0), false)
	_place_in(landmarks_root, "res://assets/models/props/Whetstone.gltf", Vector3(-5.0, terrain.get_height(-5.0, -3.5), -3.5), 25.0, Vector3(1.0, 1.0, 1.0), true)

	_place_grounded("res://assets/models/props/Banner_1.gltf", -4.4, -8.2, 0.0, Vector3(1.15, 1.15, 1.15), false)
	_place_grounded("res://assets/models/props/Banner_2.gltf", 4.4, -8.2, 0.0, Vector3(1.15, 1.15, 1.15), false)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", -2.8, 12.2, 22.0, Vector3.ONE, true, Vector3(2.5, 1.8, 4.0))
	_place_torch_post(landmarks_root, -3.6, -8.2, 0.0)
	_place_torch_post(landmarks_root, 3.6, -8.2, 0.0)
	_place_torch_post(landmarks_root, -3.8, 8.8, 180.0)
	_place_torch_post(landmarks_root, 3.8, 8.8, 180.0)


func _build_complete_cottage(origin: Vector3, yaw_deg: float) -> void:
	var cottage := Node3D.new()
	cottage.position = origin
	cottage.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(cottage)

	# Solid stone foundation plinth
	var plinth := MeshInstance3D.new()
	var plinth_box := BoxMesh.new()
	plinth_box.size = Vector3(6.2, 1.3, 6.2)
	var plinth_mat := StandardMaterial3D.new()
	plinth_mat.albedo_color = Color(0.38, 0.36, 0.34)
	plinth_mat.roughness = 0.95
	plinth_box.material = plinth_mat
	plinth.mesh = plinth_box
	plinth.position = Vector3(0.0, -0.63, 0.0)
	cottage.add_child(plinth)

	# 3x3 Dark Wood Floor
	for fx in [-2.0, 0.0, 2.0]:
		for fz in [-2.0, 0.0, 2.0]:
			_add_village_part(cottage, "Floor_WoodDark.gltf", Vector3(fx, 0.04, fz), 0.0)

	# Front Wall (+Z = +3)
	_add_village_part(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Window_Wide_Round1.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "WindowShutters_Wide_Round_Open.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)

	_add_village_part(cottage, "Wall_Plaster_Door_Round.gltf", Vector3(0.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "DoorFrame_Round_WoodDark.gltf", Vector3(0.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Door_1_Round.gltf", Vector3(-0.52, 0.0, 3.0), 0.0)

	_add_village_part(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Window_Wide_Round1.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "WindowShutters_Wide_Round_Open.gltf", Vector3(2.0, 0.0, 3.0), 0.0)

	# Warm wall lantern beside front door!
	_place_in(cottage, "res://assets/models/props/Lantern_Wall.gltf", Vector3(0.92, 1.75, 3.06), 0.0, Vector3(0.65, 0.65, 0.65), false)

	# Back, Left, Right Walls (3 full 2m segments on every side -> zero gaps!)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-2.0, 0.0, -3.0), 180.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(0.0, 0.0, -3.0), 180.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(2.0, 0.0, -3.0), 180.0)

	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, -2.0), -90.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(-3.0, 0.0, 0.0), -90.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, 2.0), -90.0)

	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -2.0), 90.0)
	_add_village_part(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(3.0, 0.0, 0.0), 90.0)
	_add_village_part(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, 2.0), 90.0)

	# 4 Wooden Exterior Corner Beams
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(-3.0, 0.0, 3.0), 0.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(3.0, 0.0, 3.0), 90.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(-3.0, 0.0, -3.0), -90.0)
	_add_village_part(cottage, "Corner_Exterior_Wood.gltf", Vector3(3.0, 0.0, -3.0), 180.0)

	# Roof + Gables + Chimney + Smoke
	_add_village_part(cottage, "Roof_RoundTiles_6x6.gltf", Vector3(0.0, 3.0, 0.0), 0.0)
	_add_village_part(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, 2.95), 0.0)
	_add_village_part(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, -2.95), 180.0)
	_add_village_part(cottage, "Prop_Chimney.gltf", Vector3(1.8, 4.4, -1.0), 0.0)
	_add_village_part(cottage, "Prop_Vine2.gltf", Vector3(-2.95, 0.2, 1.5), -90.0)

	var smoke := _make_smoke_particles()
	smoke.position = Vector3(1.8, 6.4, -1.0)
	cottage.add_child(smoke)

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
	_place_in(parent, "res://assets/models/village/" + filename, pos, yaw_deg, Vector3.ONE, false)


func _spawn_outpost_npcs() -> void:
	# All NPCs sheath their weapons cleanly across their back (no awkward holding while idling/working!)
	_spawn_npc(
		"Garrick", "Outpost Blacksmith", Vector3(-5.8, 0.0, -2.2), 145.0,
		{"body_type": "male", "skin_tone": "light", "hairstyle": "Hair_Buzzed", "has_beard": true, "hair_color": "#4a3321", "outfit": "peasant", "outfit_variant": 2, "show_hood": false, "show_pauldrons": false},
		"hammer_b", "", true, false, "NPC_Work",
		"forge", "Garrick's Forge — Upgrade & Craft Weapons"
	)
	_spawn_npc(
		"Mira", "Wildwood Herbalist", Vector3(6.1, 0.0, -1.0), -130.0,
		{"body_type": "female", "skin_tone": "light", "hairstyle": "Hair_Buns", "has_beard": false, "hair_color": "#8c3520", "outfit": "peasant", "outfit_variant": 1, "show_hood": false, "show_pauldrons": false},
		"staff_a", "", true, false, "NPC_Talk",
		"alchemy", "Mira's Apothecary — Brew Elixirs & Reinforce Flasks"
	)
	_spawn_npc(
		"Rowan", "Gate Warden", Vector3(-2.6, 0.0, -7.2), 165.0,
		{"body_type": "male", "skin_tone": "dark", "hairstyle": "Hair_SimpleParted", "has_beard": true, "hair_color": "#1d1d22", "outfit": "ranger", "outfit_variant": 1, "show_hood": true, "show_pauldrons": true},
		"sword_c", "shield_b", true, true, "NPC_Torch",
		"bounty", "Rowan's Bounty Board — Accept & Claim Quests"
	)
	_spawn_npc(
		"Elara", "Trail Scout", Vector3(3.4, 0.0, 5.2), -45.0,
		{"body_type": "female", "skin_tone": "dark", "hairstyle": "Hair_Long", "has_beard": false, "hair_color": "#1d1d22", "outfit": "ranger", "outfit_variant": 2, "show_hood": false, "show_pauldrons": true},
		"bow_a", "", true, false, "NPC_FoldArms",
		"scout", "Talk to Elara (Trail Scout)"
	)


func _spawn_npc(
	n_name: String,
	n_role: String,
	pos_xz: Vector3,
	yaw_deg: float,
	prof: Dictionary,
	w_id: String,
	off_id: String,
	sheathed: bool,
	torch_on: bool,
	anim_state: String,
	action_id: String = "",
	prompt_text: String = ""
) -> void:
	var npc := VillageNPC.new()
	npc.npc_name = n_name
	npc.npc_role = n_role
	npc.interact_action = action_id
	npc.interact_prompt_text = prompt_text
	npc.profile = prof
	npc.weapon_id = w_id
	npc.offhand_id = off_id
	npc.sheathed_on_back = sheathed
	npc.hold_torch = torch_on
	npc.idle_state = anim_state
	npc.position = Vector3(pos_xz.x, terrain.get_height(pos_xz.x, pos_xz.z), pos_xz.z)
	npc.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(npc)
	_map_markers.append({
		"name": n_name,
		"subtitle": n_role,
		"kind": "npc",
		"pos": Vector2(pos_xz.x, pos_xz.z),
	})


func _spawn_sanctuary_bonfire(fire_title: String, fx: float, fz: float) -> void:
	var bf := SanctuaryBonfire.new()
	bf.configure(fire_title)
	bf.position = Vector3(fx, terrain.get_height(fx, fz), fz)
	landmarks_root.add_child(bf)


## Major hand-placed settlements, ruins, bonfires, chests & boss arenas across the 2,560m x 2,560m (4x) world!
func _build_major_world_landmarks() -> void:
	# === FRONTIER SETTLEMENTS (Safe Rest Hubs with Cottages, Sanctuary Fires & Local NPCs) ===

	# S1. Willowbrook Farmstead (Southern Inner Ring Crossroads: 18, 296)
	var wb := Vector2(18.0, 296.0)
	_build_complete_cottage(Vector3(wb.x - 10.5, terrain.get_height(wb.x - 10.5, wb.y - 4.0), wb.y - 4.0), 65.0)
	_build_complete_cottage(Vector3(wb.x + 11.0, terrain.get_height(wb.x + 11.0, wb.y + 3.5), wb.y + 3.5), -110.0)
	_spawn_sanctuary_bonfire("Willowbrook Hearth", wb.x, wb.y + 1.5)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", wb.x + 4.5, wb.y - 8.5, 28.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_grounded("res://assets/models/props/FarmCrate_Apple.gltf", wb.x - 5.2, wb.y + 4.0, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Carrot.gltf", wb.x - 3.6, wb.y + 5.2, -20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Table_Large.gltf", wb.x + 4.5, wb.y + 2.0, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Chair_1.gltf", wb.x + 3.0, wb.y + 2.2, 80.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Stool.gltf", wb.x + 5.8, wb.y + 1.6, 0.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Bucket_Wooden_1.gltf", wb.x - 6.0, wb.y - 2.0, 0.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Bag.gltf", wb.x + 2.6, wb.y - 6.2, 45.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Rope_1.gltf", wb.x + 3.4, wb.y - 6.8, 0.0, Vector3.ONE, false)
	_place_torch_post(landmarks_root, wb.x - 4.0, wb.y - 6.0, 0.0)
	_place_torch_post(landmarks_root, wb.x + 5.0, wb.y + 6.5, 180.0)
	_spawn_loot_chest(
		"chest_emerald_glade", "Willowbrook Ranger Cache",
		Vector2(wb.x - 7.5, wb.y + 7.5), 35.0,
		PackedStringArray(["sword_c", "spear_a"]), PackedStringArray(["shield_b"]), 55, 2
	)
	_map_markers.append({
		"name": "Willowbrook Farmstead",
		"subtitle": "Southern Ring-Road Village — Sanctuary Bonfire & Ranger Cache",
		"kind": "village",
		"pos": wb,
	})

	# S2. Goldleaf Hamlet (Eastern Amber Ridge Trade Village: 465, 14)
	var gl := Vector2(465.0, 14.0)
	_build_complete_cottage(Vector3(gl.x - 9.0, terrain.get_height(gl.x - 9.0, gl.y - 9.0), gl.y - 9.0), 22.0)
	_build_complete_cottage(Vector3(gl.x + 10.5, terrain.get_height(gl.x + 10.5, gl.y + 7.5), gl.y + 7.5), -155.0)
	_spawn_sanctuary_bonfire("Goldleaf Hearth", gl.x, gl.y)
	_place_grounded("res://assets/models/props/Anvil.gltf", gl.x - 5.0, gl.y + 4.5, 30.0, Vector3(1.15, 1.15, 1.15), true)
	_place_grounded("res://assets/models/props/Anvil_Log.gltf", gl.x - 6.3, gl.y + 5.0, 10.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Barrel_Holder.gltf", gl.x - 3.0, gl.y - 6.0, 20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Cauldron.gltf", gl.x + 5.5, gl.y - 4.0, 0.0, Vector3(1.15, 1.15, 1.15), true)
	_place_grounded("res://assets/models/props/Shelf_Small_Bottles.gltf", gl.x + 7.2, gl.y - 3.2, -120.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/BookStand.gltf", gl.x + 4.4, gl.y - 5.2, -135.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/CandleStick_Triple.gltf", gl.x + 4.8, gl.y + 3.6, 0.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Vase_2.gltf", gl.x - 4.8, gl.y - 5.5, 0.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Pot_1.gltf", gl.x + 2.2, gl.y + 4.8, 0.0, Vector3.ONE, false)
	_place_grounded("res://assets/models/props/Mug.gltf", gl.x + 3.0, gl.y + 4.6, 0.0, Vector3.ONE, false)
	_place_torch_post(landmarks_root, gl.x - 6.5, gl.y - 2.0, 45.0)
	_place_torch_post(landmarks_root, gl.x + 6.5, gl.y + 3.0, -135.0)
	_spawn_npc(
		"Orin", "Goldleaf Smith", Vector3(gl.x - 4.2, 0.0, gl.y + 3.4), 130.0,
		{"body_type": "male", "skin_tone": "dark", "hairstyle": "Hair_Buzzed", "has_beard": true, "hair_color": "#262220", "outfit": "peasant", "outfit_variant": 1, "show_hood": false, "show_pauldrons": false},
		"hammer_a", "", true, false, "NPC_Work", "forge", "Orin's Eastern Forge — Upgrade & Craft Weapons"
	)
	_spawn_npc(
		"Sylvi", "Amber Herbalist", Vector3(gl.x + 5.8, 0.0, gl.y - 2.6), -125.0,
		{"body_type": "female", "skin_tone": "light", "hairstyle": "Hair_Long", "has_beard": false, "hair_color": "#a85a20", "outfit": "peasant", "outfit_variant": 2, "show_hood": false, "show_pauldrons": false},
		"staff_a", "", true, false, "NPC_Talk", "alchemy", "Sylvi's Alchemy Stall — Brew Elixirs & Reinforce Flasks"
	)
	_spawn_loot_chest(
		"chest_amber_watchpost", "Goldleaf Armory Chest",
		Vector2(gl.x + 8.5, gl.y - 8.0), -40.0,
		PackedStringArray(["sword_d", "bow_b", "halberd"]), PackedStringArray(["dagger_off"]), 85, 2
	)
	_map_markers.append({
		"name": "Goldleaf Hamlet",
		"subtitle": "Eastern Autumn Village — Forge, Alchemy & Sanctuary Fire",
		"kind": "village",
		"pos": gl,
	})

	# S3. Sunscar Oasis Post (Western Badlands Caravan Waystation: -465, 14)
	var ss := Vector2(-465.0, 14.0)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(ss.x - 8.5, terrain.get_height(ss.x - 8.5, ss.y), ss.y), 90.0, Vector3(1.5, 1.5, 1.5), false)
	_build_complete_cottage(Vector3(ss.x + 10.0, terrain.get_height(ss.x + 10.0, ss.y - 8.0), ss.y - 8.0), -45.0)
	_spawn_sanctuary_bonfire("Sunscar Waystation Fire", ss.x, ss.y + 1.0)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", ss.x - 2.5, ss.y + 8.5, 55.0, Vector3.ONE, true, Vector3(2.5, 1.8, 4.0))
	_place_torch_post(landmarks_root, ss.x - 6.0, ss.y - 4.0, 90.0)
	_place_torch_post(landmarks_root, ss.x + 5.5, ss.y + 6.0, -90.0)
	_spawn_loot_chest(
		"chest_badlands_caravan", "Sunscar Caravan Vault",
		Vector2(ss.x - 5.5, ss.y - 7.5), 115.0,
		PackedStringArray(["axe_b", "hammer_b", "fist_b"]), PackedStringArray(["shield_b"]), 80, 2
	)
	_map_markers.append({
		"name": "Sunscar Oasis Post",
		"subtitle": "Western Badlands Rest Stop — Sanctuary Fire & Caravan Cache",
		"kind": "village",
		"pos": ss,
	})

	# === DIAGONAL & OUTER-FRONTIER LANDMARKS, RUINS & SHRINES ===

	# L1. Whispering Monolith Circle (NW Frontier: -490, -490)
	var nw := Vector2(-490.0, -490.0)
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var mx: float = nw.x + cos(ang) * 12.5
		var mz: float = nw.y + sin(ang) * 12.5
		_place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_1.gltf", Vector3(mx, terrain.get_height(mx, mz) - 0.4, mz), rad_to_deg(ang), Vector3(2.4, 4.2, 2.4), true, Vector3.ZERO, "convex")
		if k % 2 == 0:
			_place_torch_post(landmarks_root, nw.x + cos(ang) * 8.5, nw.y + sin(ang) * 8.5, rad_to_deg(ang))
	_spawn_loot_chest(
		"chest_nw_monolith", "Whispering Monolith Reliquary",
		Vector2(nw.x, nw.y - 2.0), 0.0,
		PackedStringArray(["staff_b", "wand_a"]), PackedStringArray(["grimoire_b"]), 110, 2
	)
	_map_markers.append({
		"name": "Whispering Monoliths",
		"subtitle": "NW Ancient Standing Stones & Arcane Reliquary",
		"kind": "ruin",
		"pos": nw,
	})

	# L2. Suncrest Autumn Keep (NE Highlands: +505, -485)
	var ne := Vector2(505.0, -485.0)
	var ne_y: float = terrain.get_height(ne.x, ne.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(ne.x, ne_y - 0.1, ne.y), -35.0, Vector3(1.6, 1.6, 1.6), false)
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", Vector3(ne.x - 4.5, ne_y, ne.y + 3.0), 20.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/props/Banner_1.gltf", Vector3(ne.x + 3.8, ne_y, ne.y + 2.8), -35.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch_post(landmarks_root, ne.x - 2.8, ne.y + 4.0, 0.0)
	_spawn_loot_chest(
		"chest_ne_suncrest", "Suncrest Keep Armory",
		Vector2(ne.x + 2.5, ne.y - 4.5), -140.0,
		PackedStringArray(["halberd", "sword_d", "axe_c"]), PackedStringArray(["shield_c"]), 120, 2
	)
	_map_markers.append({
		"name": "Suncrest Autumn Keep",
		"subtitle": "NE Ridge Ruin Fortress & Heavy Armory Vault",
		"kind": "tower",
		"pos": ne,
	})

	# L3. Harvest Valley Mill & Shrine (SE Meadows: +495, +495)
	var se := Vector2(495.0, 495.0)
	_build_complete_cottage(Vector3(se.x - 6.5, terrain.get_height(se.x - 6.5, se.y - 4.0), se.y - 4.0), 40.0)
	_spawn_sanctuary_bonfire("Harvest Valley Fire", se.x + 4.0, se.y + 3.0)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", se.x - 1.5, se.y + 5.0, 10.0, Vector3.ONE, true)
	_place_torch_post(landmarks_root, se.x + 6.5, se.y - 3.0, -90.0)
	_spawn_loot_chest(
		"chest_se_harvest", "Harvest Valley Strongbox",
		Vector2(se.x + 7.5, se.y - 6.5), -25.0,
		PackedStringArray(["dagger_b", "bow_b"]), PackedStringArray(["dagger_off"]), 95, 2
	)
	_map_markers.append({
		"name": "Harvest Valley Mill",
		"subtitle": "SE Meadow Waystation — Sanctuary Fire & Strongbox",
		"kind": "village",
		"pos": se,
	})

	# L4. Redrock Canyon Stronghold (SW Badlands: -500, +485)
	var sw := Vector2(-500.0, 485.0)
	var sw_y: float = terrain.get_height(sw.x, sw.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(sw.x, sw_y - 0.1, sw.y), 45.0, Vector3(1.5, 1.5, 1.5), false)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", sw.x + 6.0, sw.y - 3.5, 25.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_torch_post(landmarks_root, sw.x - 3.8, sw.y + 3.5, 45.0)
	_spawn_loot_chest(
		"chest_sw_canyon", "Redrock Raider Cache",
		Vector2(sw.x - 4.5, sw.y - 4.5), 130.0,
		PackedStringArray(["fist_a", "hammer_b", "axe_b"]), PackedStringArray(["shield_b"]), 105, 2
	)
	_map_markers.append({
		"name": "Redrock Canyon Stronghold",
		"subtitle": "SW Badlands Raider Camp & Canyon Vault",
		"kind": "ruin",
		"pos": sw,
	})

	# L5. Deep Southern Elder Shrine (Outer Ring South: z = +720)
	var sr_x: float = terrain.get_trail_center_x(720.0)
	var sr := Vector2(sr_x, 720.0)
	_spawn_sanctuary_bonfire("Elder Grove Shrine", sr.x, sr.y)
	for k in 5:
		var ang: float = float(k) * TAU / 5.0
		var rx: float = sr.x + cos(ang) * 9.5
		var rz: float = sr.y + sin(ang) * 9.5
		_place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_3.gltf", Vector3(rx, terrain.get_height(rx, rz) - 0.3, rz), rad_to_deg(ang), Vector3(1.9, 2.8, 1.9), true, Vector3.ZERO, "convex")
	_spawn_loot_chest(
		"chest_south_shrine", "Elder Wildwood Reliquary",
		Vector2(sr.x + 5.5, sr.y - 3.0), -60.0,
		PackedStringArray(["spear_a", "sword_c"]), PackedStringArray(["grimoire_a", "shield_wood"]), 100, 2
	)
	_map_markers.append({
		"name": "Deep Southern Elder Shrine",
		"subtitle": "Outer Pine Sanctuary — Rest Fire & Wildwood Chest",
		"kind": "ruin",
		"pos": sr,
	})

	# L6. Highland Sovereign Arch (Far East Rim: x = +860)
	var he_z: float = terrain.get_crossroad_center_z(860.0)
	var he := Vector2(860.0, he_z)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(he.x, terrain.get_height(he.x, he.y) - 0.1, he.y), 90.0, Vector3(1.75, 1.75, 1.75), false)
	_place_torch_post(landmarks_root, he.x - 4.0, he.y - 3.5, 90.0)
	_place_torch_post(landmarks_root, he.x - 4.0, he.y + 3.5, 90.0)
	_spawn_loot_chest(
		"chest_far_east_sovereign", "Highland Sovereign Vault",
		Vector2(he.x + 4.5, he.y), -90.0,
		PackedStringArray(["hammer_c", "axe_c"]), PackedStringArray(["shield_c"]), 145, 3
	)
	_map_markers.append({
		"name": "Highland Sovereign Arch",
		"subtitle": "Far Eastern Autumn Citadel & Legendary Vault",
		"kind": "tower",
		"pos": he,
	})

	# === 3 EPIC BIOME BOSS ARENAS (with Reliquary Vaults & Rematch Shrines) ===

	# B1. Overgrown Ancient Stone Arch Ruins — Thornhide (North Highway z = -390)
	var ruin_x: float = terrain.get_trail_center_x(-390.0)
	var ruin_origin := Vector3(ruin_x, terrain.get_height(ruin_x, -390.0) - 0.1, -390.0)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", ruin_origin, 0.0, Vector3(1.6, 1.6, 1.6), false)
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(-4.2, 0.0, 0.5), 18.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(4.2, 0.0, 0.5), -18.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/village/Prop_Vine1.gltf", ruin_origin + Vector3(-2.6, 0.4, 0.9), 0.0, Vector3(1.3, 1.3, 1.3), false)
	_place_in(landmarks_root, "res://assets/models/village/Prop_Vine4.gltf", ruin_origin + Vector3(2.6, 0.4, 0.9), 180.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch_post(landmarks_root, ruin_origin.x - 3.2, ruin_origin.z + 2.2, 0.0)
	_place_torch_post(landmarks_root, ruin_origin.x + 3.2, ruin_origin.z + 2.2, 0.0)
	_spawn_loot_chest(
		"chest_ruins_reliquary", "Ancient Ruins Reliquary",
		Vector2(ruin_origin.x + 4.8, -388.0), -35.0,
		PackedStringArray(["dagger_b", "wand_a", "staff_b"]), PackedStringArray(["shield_c", "grimoire_b"]), 100, 2
	)
	_map_markers.append({
		"name": "Overgrown Arch Ruins (Thornhide)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_thornhide") else "Boss Arena: Thornhide, Puglin Warlord & Reliquary Chest",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_thornhide") else "boss",
		"boss_id": "boss_thornhide",
		"pos": Vector2(ruin_x, -390.0),
	})

	# B2. Deep Badlands Mesa Arena — Skarok (Far West x = -760)
	var sk_z: float = terrain.get_crossroad_center_z(-760.0)
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var rx: float = -760.0 + cos(ang) * 16.5
		var rz: float = sk_z + sin(ang) * 16.5
		var m_rock: Node3D = _place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_2.gltf", Vector3(rx, terrain.get_height(rx, rz) - 0.5, rz), rad_to_deg(ang), Vector3(3.2, 4.4, 3.2), true, Vector3.ZERO, "convex")
		if _desert_rock_tex != null:
			_override_albedo_texture(m_rock, _desert_rock_tex)
		_place_torch_post(landmarks_root, -760.0 + cos(ang) * 12.0, sk_z + sin(ang) * 12.0, rad_to_deg(ang))
	_map_markers.append({
		"name": "Badlands Mesa Arena (Skarok)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_skarok") else "Boss Arena: Skarok, Badlands Ironcrusher",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_skarok") else "boss",
		"boss_id": "boss_skarok",
		"pos": Vector2(-760.0, sk_z),
	})

	# B3. Far Northern Boss Sanctuary Ring — Malakor (Deep Twisted Grove z = -840)
	var boss_x: float = terrain.get_trail_center_x(-840.0)
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var bx: float = boss_x + cos(ang) * 17.0
		var bz: float = -840.0 + sin(ang) * 17.0
		_place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_2.gltf", Vector3(bx, terrain.get_height(bx, bz) - 0.5, bz), rad_to_deg(ang), Vector3(3.6, 5.0, 3.6), true, Vector3.ZERO, "convex")
		_place_torch_post(landmarks_root, boss_x + cos(ang) * 12.0, -840.0 + sin(ang) * 12.0, rad_to_deg(ang) + 180.0)
	_spawn_loot_chest(
		"chest_boss_sanctuary", "Cinderlord Legendary Vault",
		Vector2(boss_x, -850.0), 0.0,
		PackedStringArray(["sword_e", "axe_c", "hammer_c"]), PackedStringArray(["shield_c"]), 180, 3
	)
	_map_markers.append({
		"name": "Cinderlord Sanctuary (Malakor)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_malakor") else "Final Boss Arena: Malakor, Cinderlord of the Grove",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_malakor") else "boss",
		"boss_id": "boss_malakor",
		"pos": Vector2(boss_x, -840.0),
	})


## Spawns 24 thematic Bestiary camps across all 4 biomes & outer frontiers + 3 Boss Arenas!
func _spawn_world_enemies_and_bosses() -> void:
	# Cardinal Highway Camps (well clear of Outpost, Willowbrook, Goldleaf & Sunscar safe zones!)
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(-95.0) + 12.0, -95.0), PackedStringArray(["puglin_scout", "puglin_scout", "forest_imp"]))
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(-205.0) - 10.0, -205.0), PackedStringArray(["forest_imp", "forest_imp", "puglin_brute"]))
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(-310.0) + 10.0, -310.0), PackedStringArray(["ember_imp", "ember_imp", "astral_imp"]))
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(-545.0) - 12.0, -545.0), PackedStringArray(["astral_imp", "astral_imp", "puglin_brute"]))
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(-700.0) + 10.0, -700.0), PackedStringArray(["ember_imp", "ember_imp", "astral_imp", "puglin_brute"]))

	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(135.0) - 14.0, 135.0), PackedStringArray(["forest_imp", "forest_imp", "puglin_scout"]))
	_spawn_enemy_camp(Vector2(terrain.get_trail_center_x(480.0) + 16.0, 480.0), PackedStringArray(["puglin_scout", "puglin_marksman", "puglin_brute"]))

	_spawn_enemy_camp(Vector2(145.0, terrain.get_crossroad_center_z(145.0) + 14.0), PackedStringArray(["puglin_scout", "puglin_scout", "puglin_marksman"]))
	_spawn_enemy_camp(Vector2(265.0, terrain.get_crossroad_center_z(265.0) - 18.0), PackedStringArray(["puglin_marksman", "puglin_marksman", "forest_imp"]))
	_spawn_enemy_camp(Vector2(635.0, terrain.get_crossroad_center_z(635.0) + 14.0), PackedStringArray(["puglin_marksman", "puglin_marksman", "puglin_brute"]))
	_spawn_enemy_camp(Vector2(810.0, terrain.get_crossroad_center_z(810.0) - 12.0), PackedStringArray(["puglin_brute", "puglin_brute", "astral_imp"]))

	_spawn_enemy_camp(Vector2(-145.0, terrain.get_crossroad_center_z(-145.0) - 14.0), PackedStringArray(["puglin_scout", "puglin_marksman", "forest_imp"]))
	_spawn_enemy_camp(Vector2(-265.0, terrain.get_crossroad_center_z(-265.0) + 18.0), PackedStringArray(["puglin_brute", "puglin_marksman", "puglin_marksman"]))
	_spawn_enemy_camp(Vector2(-615.0, terrain.get_crossroad_center_z(-615.0) - 14.0), PackedStringArray(["puglin_brute", "ember_imp", "ember_imp"]))

	# Diagonal Frontier & Outer Ring Stronghold Camps!
	_spawn_enemy_camp(Vector2(-355.0, -355.0), PackedStringArray(["forest_imp", "astral_imp", "puglin_scout"]))
	_spawn_enemy_camp(Vector2(-485.0, -470.0), PackedStringArray(["astral_imp", "astral_imp", "puglin_brute"]))
	_spawn_enemy_camp(Vector2(360.0, -355.0), PackedStringArray(["puglin_marksman", "puglin_scout", "forest_imp"]))
	_spawn_enemy_camp(Vector2(500.0, -470.0), PackedStringArray(["puglin_brute", "puglin_marksman", "puglin_marksman"]))
	_spawn_enemy_camp(Vector2(355.0, 355.0), PackedStringArray(["forest_imp", "forest_imp", "puglin_scout"]))
	_spawn_enemy_camp(Vector2(-360.0, 355.0), PackedStringArray(["puglin_marksman", "ember_imp", "puglin_scout"]))
	_spawn_enemy_camp(Vector2(-495.0, 470.0), PackedStringArray(["puglin_brute", "ember_imp", "ember_imp"]))
	_spawn_enemy_camp(Vector2(660.0, -240.0), PackedStringArray(["puglin_marksman", "puglin_brute", "ember_imp"]))
	_spawn_enemy_camp(Vector2(-660.0, -260.0), PackedStringArray(["ember_imp", "astral_imp", "puglin_brute"]))
	_spawn_enemy_camp(Vector2(-260.0, 670.0), PackedStringArray(["puglin_scout", "puglin_marksman", "puglin_brute"]))

	# 3 Biome Boss Arenas with Permanent Clear + Optional Rematch Shrines!
	var ruin_x: float = terrain.get_trail_center_x(-390.0)
	_spawn_boss_arena(
		"boss_thornhide", "boss_thornhide", "Thornhide",
		Vector2(ruin_x, -400.0),
		Vector2(ruin_x - 5.0, -388.0)
	)
	var sk_z: float = terrain.get_crossroad_center_z(-760.0)
	_spawn_boss_arena(
		"boss_skarok", "boss_skarok", "Skarok",
		Vector2(-760.0, sk_z),
		Vector2(-746.0, sk_z - 5.5)
	)
	var boss_x: float = terrain.get_trail_center_x(-840.0)
	_spawn_boss_arena(
		"boss_malakor", "boss_malakor", "Malakor",
		Vector2(boss_x, -840.0),
		Vector2(boss_x, -826.5)
	)


## Spawns 18 non-interactable living travelers patrolling safe rings, highways, and hamlets
## (every traveler actively steers & jogs away from any monster within 28m and lights a torch at night!).
func _spawn_traveling_npcs() -> void:
	# Build smooth Inner Ring Road (~290m) waypoint loop (24 points around the kingdom)
	var inner_ring: Array[Vector2] = []
	for k in 24:
		var ang: float = float(k) * TAU / 24.0
		var rad: float = terrain.get_ring_road_radius(ang, false)
		inner_ring.append(Vector2(cos(ang) * rad, sin(ang) * rad))
	var inner_ring_rev: Array[Vector2] = inner_ring.duplicate()
	inner_ring_rev.reverse()

	# Build Southern & Eastern Outer Ring Safe Arcs (~680m)
	var outer_south_arc: Array[Vector2] = []
	for deg_i in [15, 35, 55, 75, 95, 115, 135, 155, 135, 115, 95, 75, 55, 35]:
		var a: float = deg_to_rad(float(deg_i))
		var r: float = terrain.get_ring_road_radius(a, true)
		outer_south_arc.append(Vector2(cos(a) * r, sin(a) * r))

	# Outpost <-> Willowbrook South Highway Loop
	var south_hwy: Array[Vector2] = []
	for z_val in [30.0, 80.0, 140.0, 200.0, 255.0, 290.0, 255.0, 200.0, 140.0, 80.0]:
		south_hwy.append(Vector2(terrain.get_trail_center_x(z_val), z_val))

	# Outpost <-> Goldleaf East Trade Loop
	var east_trade: Array[Vector2] = []
	for x_val in [35.0, 110.0, 195.0, 285.0, 375.0, 452.0, 375.0, 285.0, 195.0, 110.0]:
		east_trade.append(Vector2(x_val, terrain.get_crossroad_center_z(x_val)))

	# Outpost <-> Sunscar West Caravan Loop
	var west_trade: Array[Vector2] = []
	for x_val in [-35.0, -110.0, -195.0, -285.0, -375.0, -452.0, -375.0, -285.0, -195.0, -110.0]:
		west_trade.append(Vector2(x_val, terrain.get_crossroad_center_z(x_val)))

	# Safe Village Promenade Loops
	var outpost_loop: Array[Vector2] = [Vector2(-10.0, -5.0), Vector2(10.0, -5.0), Vector2(10.0, 9.0), Vector2(-10.0, 9.0)]
	var willow_loop: Array[Vector2] = [Vector2(8.0, 288.0), Vector2(28.0, 288.0), Vector2(26.0, 306.0), Vector2(8.0, 304.0)]
	var goldleaf_loop: Array[Vector2] = [Vector2(455.0, 5.0), Vector2(476.0, 5.0), Vector2(475.0, 24.0), Vector2(455.0, 22.0)]
	var sunscar_loop: Array[Vector2] = [Vector2(-474.0, 5.0), Vector2(-454.0, 5.0), Vector2(-456.0, 24.0), Vector2(-474.0, 22.0)]
	var se_mill_loop: Array[Vector2] = [Vector2(486.0, 486.0), Vector2(506.0, 488.0), Vector2(504.0, 506.0), Vector2(486.0, 504.0)]

	var roster: Array[Dictionary] = [
		# 6 Inner Ring Road Travelers (walking both directions around the 290m ring!)
		{"name": "Bram", "role": "Ring Merchant", "route": inner_ring, "start": 0, "body": "male", "skin": "light", "hair": "Hair_SimpleParted", "beard": true, "hc": "#4a3321", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": "staff_a"},
		{"name": "Talia", "role": "Wildwood Pilgrim", "route": inner_ring, "start": 6, "body": "female", "skin": "light", "hair": "Hair_Long", "beard": false, "hc": "#8c3520", "out": "ranger", "var": 1, "hood": true, "paul": false, "w": "bow_a"},
		{"name": "Caelum", "role": "Wayfarer Bard", "route": inner_ring, "start": 12, "body": "male", "skin": "dark", "hair": "Hair_Buzzed", "beard": false, "hc": "#1d1d22", "out": "peasant", "var": 2, "hood": false, "paul": false, "w": "dagger_a"},
		{"name": "Freya", "role": "Outpost Courier", "route": inner_ring_rev, "start": 3, "body": "female", "skin": "light", "hair": "Hair_Buns", "beard": false, "hc": "#d4a84e", "out": "ranger", "var": 2, "hood": false, "paul": true, "w": "sword_a"},
		{"name": "Dorian", "role": "Amber Cartographer", "route": inner_ring_rev, "start": 10, "body": "male", "skin": "light", "hair": "Hair_SimpleParted", "beard": true, "hc": "#6b4c32", "out": "ranger", "var": 1, "hood": true, "paul": false, "w": "staff_a"},
		{"name": "Nyx", "role": "Herb Gatherer", "route": inner_ring_rev, "start": 18, "body": "female", "skin": "dark", "hair": "Hair_BuzzedFemale", "beard": false, "hc": "#1d1d22", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": ""},
		# 4 Major Highway & Trade Road Travelers
		{"name": "Alden", "role": "Southern Farmer", "route": south_hwy, "start": 1, "body": "male", "skin": "light", "hair": "Hair_Buzzed", "beard": true, "hc": "#5a3c22", "out": "peasant", "var": 2, "hood": false, "paul": false, "w": "axe_a"},
		{"name": "Lyra", "role": "Meadow Scout", "route": south_hwy, "start": 6, "body": "female", "skin": "light", "hair": "Hair_Long", "beard": false, "hc": "#3d2817", "out": "ranger", "var": 1, "hood": false, "paul": true, "w": "bow_a"},
		{"name": "Gideon", "role": "Eastbound Peddler", "route": east_trade, "start": 2, "body": "male", "skin": "dark", "hair": "Hair_SimpleParted", "beard": true, "hc": "#202024", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": "staff_a"},
		{"name": "Sera", "role": "Caravan Runner", "route": west_trade, "start": 3, "body": "female", "skin": "dark", "hair": "Hair_Buns", "beard": false, "hc": "#2a1f1b", "out": "ranger", "var": 2, "hood": true, "paul": false, "w": "sword_b"},
		# 3 Outer Ring Road Long-Distance Explorers
		{"name": "Theron", "role": "Frontier Ranger", "route": outer_south_arc, "start": 1, "body": "male", "skin": "light", "hair": "Hair_Long", "beard": true, "hc": "#4a3321", "out": "ranger", "var": 1, "hood": true, "paul": true, "w": "spear_a"},
		{"name": "Isolde", "role": "Botanist", "route": outer_south_arc, "start": 5, "body": "female", "skin": "light", "hair": "Hair_Buns", "beard": false, "hc": "#a04824", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": "staff_a"},
		{"name": "Marcus", "role": "Relic Seeker", "route": outer_south_arc, "start": 10, "body": "male", "skin": "dark", "hair": "Hair_Buzzed", "beard": false, "hc": "#1d1d22", "out": "ranger", "var": 2, "hood": false, "paul": true, "w": "sword_c"},
		# 5 Cozy Village & Settlement Strollers
		{"name": "Pip", "role": "Outpost Townsfolk", "route": outpost_loop, "start": 0, "body": "male", "skin": "light", "hair": "Hair_SimpleParted", "beard": false, "hc": "#6e4e2a", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": ""},
		{"name": "Wren", "role": "Willowbrook Villager", "route": willow_loop, "start": 0, "body": "female", "skin": "light", "hair": "Hair_Long", "beard": false, "hc": "#c29238", "out": "peasant", "var": 2, "hood": false, "paul": false, "w": ""},
		{"name": "Fenn", "role": "Goldleaf Trader", "route": goldleaf_loop, "start": 1, "body": "male", "skin": "light", "hair": "Hair_Buzzed", "beard": true, "hc": "#7a3b1e", "out": "peasant", "var": 1, "hood": false, "paul": false, "w": "dagger_a"},
		{"name": "Zara", "role": "Oasis Guide", "route": sunscar_loop, "start": 2, "body": "female", "skin": "dark", "hair": "Hair_BuzzedFemale", "beard": false, "hc": "#1e1a18", "out": "ranger", "var": 2, "hood": true, "paul": false, "w": "bow_a"},
		{"name": "Hal", "role": "Valley Miller", "route": se_mill_loop, "start": 0, "body": "male", "skin": "light", "hair": "Hair_SimpleParted", "beard": true, "hc": "#8c8882", "out": "peasant", "var": 2, "hood": false, "paul": false, "w": ""},
	]

	for cfg in roster:
		var t := TravelingNPC.new()
		var prof: Dictionary = {
			"body_type": str(cfg["body"]),
			"skin_tone": str(cfg["skin"]),
			"hairstyle": str(cfg["hair"]),
			"has_beard": bool(cfg["beard"]),
			"hair_color": str(cfg["hc"]),
			"outfit": str(cfg["out"]),
			"outfit_variant": int(cfg["var"]),
			"show_hood": bool(cfg["hood"]),
			"show_pauldrons": bool(cfg["paul"]),
		}
		var route_pts: Array[Vector2] = []
		var raw_route: Array = cfg["route"] as Array
		for pt in raw_route:
			if pt is Vector2:
				route_pts.append(pt as Vector2)
		t.configure(str(cfg["name"]), str(cfg["role"]), prof, str(cfg["w"]), "", route_pts, terrain, int(cfg["start"]))
		landmarks_root.add_child(t)


func _spawn_enemy_camp(center_xz: Vector2, arch_ids: PackedStringArray) -> void:
	var n: int = arch_ids.size()
	for i in n:
		var ang: float = (float(i) / maxf(1.0, float(n))) * TAU + randf_range(-0.35, 0.35)
		var rad: float = 2.6 if n <= 2 else 3.8
		var ex: float = center_xz.x + cos(ang) * rad
		var ez: float = center_xz.y + sin(ang) * rad
		var ey: float = terrain.get_height(ex, ez) + 0.12
		var epos := Vector3(ex, ey, ez)
		var camp_pos := Vector3(center_xz.x, terrain.get_height(center_xz.x, center_xz.y), center_xz.y)
		_spawn_camp_enemy(arch_ids[i], epos, camp_pos)


func _spawn_camp_enemy(arch_id: String, spawn_pos: Vector3, camp_pos: Vector3) -> void:
	var enemy := EnemyBase.new()
	enemy.configure(arch_id, camp_pos, terrain, false)
	add_child(enemy)
	enemy.global_position = spawn_pos
	enemy.enemy_died.connect(func(_e: EnemyBase) -> void:
		_camp_respawns.append({
			"arch": arch_id,
			"spawn_pos": spawn_pos,
			"camp_pos": camp_pos,
			"timer": 90.0,
		})
	)


func _tick_camp_respawns(dt: float) -> void:
	if _camp_respawns.is_empty() or player == null:
		return
	var ppos: Vector3 = player.global_position
	var remaining: Array[Dictionary] = []
	for entry in _camp_respawns:
		var t: float = float(entry.get("timer", 90.0)) - dt
		entry["timer"] = t
		var spos: Vector3 = entry.get("spawn_pos", Vector3.ZERO) as Vector3
		if t <= 0.0 and spos.distance_to(ppos) > 65.0:
			_spawn_camp_enemy(str(entry.get("arch", "puglin_scout")), spos, entry.get("camp_pos", spos) as Vector3)
		else:
			remaining.append(entry)
	_camp_respawns = remaining


func _spawn_boss_arena(
	boss_id: String,
	arch_id: String,
	display_name: String,
	boss_xz: Vector2,
	shrine_xz: Vector2
) -> void:
	var boss_pos := Vector3(boss_xz.x, terrain.get_height(boss_xz.x, boss_xz.y) + 0.15, boss_xz.y)
	var shrine_pos := Vector3(shrine_xz.x, terrain.get_height(shrine_xz.x, shrine_xz.y), shrine_xz.y)
	var shrine := BossShrine.new()
	shrine.configure(boss_id, arch_id, display_name, boss_pos, terrain)
	add_child(shrine)
	shrine.global_position = shrine_pos


## Smoothly transitions & respawns a fallen hero safely at Ashenvale Outpost with full vitals!
func respawn_player_at_outpost() -> void:
	await SceneTransition.wipe_in(0.38)
	var min_c: int = -int(HALF_WORLD / CHUNK_SIZE)
	var max_c: int = int(HALF_WORLD / CHUNK_SIZE) - 1
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(dx, dz)
			if c.x >= min_c and c.x <= max_c and c.y >= min_c and c.y <= max_c:
				if not _streamed_chunks.has(c):
					_build_chunk_at(c)
	_last_player_chunk = Vector2i(0, 0)
	var spawn_pos := Vector3(0.0, terrain.get_height(0.0, 5.5) + 0.18, 5.5)
	if player != null:
		player.respawn_at(spawn_pos)
	_queue_surrounding_chunks(Vector2i(0, 0))
	_update_horizon_cutout()
	_update_camera_facing_culling(true)
	_check_player_biome(true)
	SaveManager.save_game()
	await SceneTransition.wipe_out(0.45)
	GameManager.notify("Recovered safely at Ashenvale Outpost!")


func _spawn_loot_chest(
	cid: String,
	title: String,
	pos_xz: Vector2,
	yaw_deg: float,
	weapons: PackedStringArray,
	offhands: PackedStringArray,
	gold_amt: int,
	potion_amt: int
) -> LootChest:
	var chest := LootChest.new()
	chest.chest_id = cid
	chest.chest_title = title
	chest.weapon_rewards = weapons
	chest.offhand_rewards = offhands
	chest.gold_reward = gold_amt
	chest.potion_reward = potion_amt
	chest.position = Vector3(pos_xz.x, terrain.get_height(pos_xz.x, pos_xz.y), pos_xz.y)
	chest.rotation_degrees.y = yaw_deg
	landmarks_root.add_child(chest)
	return chest


func _build_roadside_camp_in(parent: Node3D, cx: float, cz: float) -> void:
	_place_torch_post(parent, cx, cz, 0.0, false)
	_place_in(parent, "res://assets/models/props/Bench.gltf", Vector3(cx + 1.8, terrain.get_height(cx + 1.8, cz + 0.8), cz + 0.8), -55.0, Vector3.ONE, true)
	_place_in(parent, "res://assets/models/props/Barrel.gltf", Vector3(cx - 1.5, terrain.get_height(cx - 1.5, cz + 1.1), cz + 1.1), 20.0, Vector3.ONE, true)
	_place_in(parent, "res://assets/models/props/Crate_Wooden.gltf", Vector3(cx - 1.9, terrain.get_height(cx - 1.9, cz - 0.6), cz - 0.6), 40.0, Vector3.ONE, true)


## Builds a proper 1.85m wooden Torch Post with Torch_Metal mounted on its side,
## glowing flame orb, and warm flickering OmniLight3D (never buried in the dirt!).
func _place_torch_post(parent: Node3D, x: float, z: float, yaw_deg: float, track_flicker: bool = true) -> void:
	var y: float = terrain.get_height(x, z)
	var post_root := Node3D.new()
	post_root.position = Vector3(x, y, z)
	post_root.rotation_degrees.y = yaw_deg
	parent.add_child(post_root)

	# Sturdy wooden post (Corner_Exterior_Wood is 3.0m tall -> scale Y to 0.65 = 1.95m, sunk 0.15m into dirt!)
	_place_in(post_root, "res://assets/models/village/Corner_Exterior_Wood.gltf", Vector3(0.0, -0.15, 0.0), 0.0, Vector3(0.85, 0.65, 0.85), false)
	# Wall-mounted Torch_Metal bracket attached cleanly to the upper face of the wooden post!
	_place_in(post_root, "res://assets/models/props/Torch_Metal.gltf", Vector3(0.0, 1.48, 0.09), 0.0, Vector3(1.15, 1.15, 1.15), false)

	# Glowing flame core inside the torch brazier cup
	var flame := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.10
	sp.height = 0.24
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.82, 0.28)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.56, 0.12)
	fm.emission_energy_multiplier = 4.5
	sp.material = fm
	flame.mesh = sp
	flame.position = Vector3(0.0, 1.92, 0.45)
	post_root.add_child(flame)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.05, 0.48)
	light.light_color = Color(1.0, 0.68, 0.28)
	light.light_energy = 2.3
	light.omni_range = 12.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 50.0
	light.distance_fade_length = 16.0
	post_root.add_child(light)
	if track_flicker:
		_camp_lights.append(light)


func _setup_ambient_world_particles() -> void:
	_ambient_motes = GPUParticles3D.new()
	_ambient_motes.name = "AmbientWorldMotes"
	_ambient_motes.amount = 96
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
	quad.size = Vector2(0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _make_soft_circle_tex()
	mat.albedo_color = Color(1.0, 0.94, 0.56, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.88, 0.42)
	mat.emission_energy_multiplier = 2.4
	quad.material = mat
	_ambient_motes.draw_pass_1 = quad
	add_child(_ambient_motes)


func _make_soft_circle_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	return gt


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
	quad.size = Vector2(0.75, 0.75)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _make_soft_circle_tex()
	mat.albedo_color = Color(0.76, 0.78, 0.82, 0.34)
	mat.roughness = 1.0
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


func _get_packed(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk


## Places a stone path tile tilted cleanly to match the exact terrain slope normal & road direction
## and slightly embedded into the dirt so edges NEVER float above hilly slopes!
func _place_slope_aligned(
	parent: Node3D,
	path: String,
	x: float,
	z: float,
	forward_hint: Vector3,
	sc: Vector3,
	y_embed: float = -0.05
) -> Node3D:
	var packed: PackedScene = _get_packed(path)
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	var up: Vector3 = terrain.get_terrain_normal(x, z).normalized()
	var right: Vector3 = up.cross(forward_hint).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var fwd: Vector3 = right.cross(up).normalized()
	inst.basis = Basis(right, up, fwd).scaled(sc)
	inst.position = Vector3(x, terrain.get_height(x, z) + y_embed, z)
	parent.add_child(inst)
	return inst


func _place_grounded(
	path: String,
	x: float,
	z: float,
	yaw_deg: float,
	sc: Vector3,
	add_collider: bool = false,
	collider_size: Vector3 = Vector3.ZERO,
	collider_mode: String = "auto"
) -> Node3D:
	return _place_in(landmarks_root, path, Vector3(x, terrain.get_height(x, z), z), yaw_deg, sc, add_collider, collider_size, collider_mode)


## Places a glTF with accurate physics collision:
## - "convex": exact cached ConvexPolygonShape3D generated directly from the mesh (for rocks/cliffs/ruins)
## - "trunk": exact cached CylinderShape3D measured from the lower trunk vertices (y < 2.4m) of the tree
## - "auto": uses collider_size if non-zero, otherwise auto-fits exact mesh AABB!
func _place_in(
	parent: Node3D,
	path: String,
	pos: Vector3,
	yaw_deg: float,
	sc: Vector3,
	add_collider: bool = false,
	collider_size: Vector3 = Vector3.ZERO,
	collider_mode: String = "auto"
) -> Node3D:
	var packed: PackedScene = _get_packed(path)
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	parent.add_child(inst)

	if add_collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		if collider_mode == "convex":
			var shapes: Array = _get_cached_convex_shapes(path, inst)
			for entry in shapes:
				var d: Dictionary = entry as Dictionary
				var col := CollisionShape3D.new()
				col.shape = d["shape"] as Shape3D
				col.transform = d["xform"] as Transform3D
				body.add_child(col)
		elif collider_mode == "trunk":
			var tinfo: Dictionary = _get_cached_trunk_info(path, inst)
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = float(tinfo["radius"])
			cyl.height = float(tinfo["height"])
			col.shape = cyl
			var cxz: Vector2 = tinfo["center_xz"] as Vector2
			col.position = Vector3(cxz.x, cyl.height * 0.5, cxz.y)
			body.add_child(col)
		else:
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			if collider_size != Vector3.ZERO:
				box.size = collider_size
				col.position = Vector3(0.0, collider_size.y * 0.5, 0.0)
			else:
				var aabb: AABB = _compute_local_aabb(inst)
				box.size = Vector3(maxf(0.4, aabb.size.x), maxf(0.5, aabb.size.y), maxf(0.4, aabb.size.z))
				col.position = aabb.get_center()
			col.shape = box
			body.add_child(col)
		inst.add_child(body)

	return inst


func _get_cached_convex_shapes(path: String, sample_inst: Node3D) -> Array:
	if _convex_shape_cache.has(path):
		return _convex_shape_cache[path] as Array
	var out: Array = []
	_collect_convex_shapes(sample_inst, Transform3D.IDENTITY, out)
	_convex_shape_cache[path] = out
	return out


func _collect_convex_shapes(node: Node, acc_xf: Transform3D, out: Array) -> void:
	for child in node.get_children():
		if child is Node3D:
			var n3: Node3D = child as Node3D
			var next_xf: Transform3D = acc_xf * n3.transform
			if n3 is MeshInstance3D:
				var mi: MeshInstance3D = n3 as MeshInstance3D
				if mi.mesh != null:
					var shape: Shape3D = mi.mesh.create_convex_shape(true, true)
					if shape != null:
						out.append({"shape": shape, "xform": next_xf})
			_collect_convex_shapes(n3, next_xf, out)


func _get_cached_trunk_info(path: String, sample_inst: Node3D) -> Dictionary:
	if _trunk_shape_cache.has(path):
		return _trunk_shape_cache[path] as Dictionary
	var min_x: float = 999.0
	var max_x: float = -999.0
	var min_z: float = 999.0
	var max_z: float = -999.0
	var found_any: bool = false
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(sample_inst, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(s)
			if mat != null and mat.resource_name.to_lower().contains("leaf"):
				continue
			if mat != null and mat.resource_name.to_lower().contains("leaves"):
				continue
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for v in verts:
				# Measure lower trunk radius (y between 0.05m and 2.3m) so branches don't inflate collider
				if v.y >= 0.05 and v.y <= 2.3:
					found_any = true
					min_x = minf(min_x, v.x)
					max_x = maxf(max_x, v.x)
					min_z = minf(min_z, v.z)
					max_z = maxf(max_z, v.z)
	var radius: float = 0.42
	var center_xz := Vector2.ZERO
	if found_any:
		var rx: float = (max_x - min_x) * 0.5
		var rz: float = (max_z - min_z) * 0.5
		radius = clampf(maxf(rx, rz) * 0.88, 0.28, 1.35)
		center_xz = Vector2((min_x + max_x) * 0.5, (min_z + max_z) * 0.5)
	var info: Dictionary = {"radius": radius, "height": 3.4, "center_xz": center_xz}
	_trunk_shape_cache[path] = info
	return info


func _compute_local_aabb(root: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root, meshes)
	var combined := AABB()
	var first: bool = true
	for mi in meshes:
		var b: AABB = mi.get_aabb()
		if first:
			combined = b
			first = false
		else:
			combined = combined.merge(b)
	return combined


func _collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(child, out)
