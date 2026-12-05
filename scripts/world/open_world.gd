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
var road_network: WorldRoadNetwork = null
var _permanent_building_pads: Array[Vector3] = [] # Vector3(x, z, clear_radius)
var _sky_mat: ShaderMaterial = null
var _foliage_shader: Shader = null
var _desert_rock_tex: Texture2D = null
var _packed_cache: Dictionary = {}
var _convex_shape_cache: Dictionary = {} # path -> Array of {shape: Shape3D, xform: Transform3D}
var _trunk_shape_cache: Dictionary = {}  # path -> Dictionary {radius: float, height: float, center_xz: Vector2}
var _foliage_mat_cache: Dictionary = {}  # tex_path|tint_hex -> ShaderMaterial (batches all biome trees!)
var _desert_rock_mat_cache: Dictionary = {} # mat_rid -> StandardMaterial3D (batches all desert rocks!)
var _shared_smoke_proc: ParticleProcessMaterial = null
var _shared_smoke_quad: QuadMesh = null
var _shared_torch_flame: SphereMesh = null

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
var _cottage_theme_idx: int = 0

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

	# Build Outpost & all 27 world landmarks FIRST so _permanent_building_pads is populated before frame-1 chunks stream!
	_build_ranger_outpost()
	_spawn_outpost_npcs()
	_build_major_world_landmarks()

	# Build 3x3 chunks immediately around the actual spawn/continue chunk so ground collider is 100% solid on frame 1!
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(spawn_chunk.x + dx, spawn_chunk.y + dz)
			if c.x >= min_c and c.x <= max_c and c.y >= min_c and c.y <= max_c:
				_build_chunk_at(c)
	_last_player_chunk = spawn_chunk
	_update_horizon_cutout()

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

	# Update visibility ranges on already-loaded chunks & ALL 28 world landmarks immediately!
	for key in _streamed_chunks.keys():
		var cnode: Node3D = _streamed_chunks[key] as Node3D
		if is_instance_valid(cnode):
			_apply_chunk_vis_ranges(cnode)
	if landmarks_root != null:
		_apply_chunk_vis_ranges(landmarks_root)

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
		elif child is GPUParticles3D:
			var gp: GPUParticles3D = child as GPUParticles3D
			gp.visibility_range_end = minf(95.0, _prop_vis_range)
			gp.visibility_range_end_margin = 16.0
		elif child is MeshInstance3D:
			var mi: MeshInstance3D = child as MeshInstance3D
			if not mi.has_meta("is_terrain_mesh"):
				var tight_v: float = float(mi.get_meta("tight_vis_range", 9999.0))
				var v_end: float = minf(_prop_vis_range, tight_v)
				mi.visibility_range_end = v_end
				mi.visibility_range_end_margin = clampf(v_end * 0.16, 4.0, 24.0)
		elif child is Node3D:
			# Skip recursing inside sleeping NPCs/enemies whose own visibility handles culling
			if not (child is VillageNPC) and not (child is TravelingNPC):
				if child.get_child_count() > 0:
					_apply_chunk_vis_ranges(child)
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
	road_network = WorldRoadNetwork.new()
	road_network.generate(WORLD_SIZE, 84729)
	terrain.set_road_network(road_network)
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

	var boss_center: Vector2 = road_network.get_node_pos("boss_malakor") if road_network != null else Vector2(42.0, -842.0)

	# 2. Organic Road Stepping Stones, Milestones & 1-2 Randomized Wilderness Micro-POIs per chunk (ZERO empty land!)
	var chunk_clear_zones: Array[Vector3] = []
	WildernessContent.populate_chunk_content(chunk_node, terrain, road_network, coord, ox, oz, CHUNK_SIZE, rng, chunk_clear_zones)

	# 3. Stacked Cliff Outcrops / Desert Sandstone Mesas (3-5 per chunk for varied rocky terrain!)
	var rock_count: int = rng.randi_range(3, 5)
	for r_i in rock_count:
		var rx: float = ox + rng.randf_range(6.0, CHUNK_SIZE - 6.0)
		var rz: float = oz + rng.randf_range(6.0, CHUNK_SIZE - 6.0)
		if Vector2(rx, rz).length() < 34.0 or terrain.get_trail_mask(rx, rz, 7.5) > 0.25:
			continue
		if _is_inside_landmark_clearing(rx, rz, 28.0) or _is_inside_clear_zones(rx, rz, chunk_clear_zones, 3.0) or Vector2(rx, rz).distance_to(boss_center) < 26.0:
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
			if Vector2(tx, tz).length() < 30.0 or terrain.get_trail_mask(tx, tz, 5.4) > 0.25:
				continue
			if _is_inside_landmark_clearing(tx, tz, 24.0) or _is_inside_clear_zones(tx, tz, chunk_clear_zones, 1.5) or Vector2(tx, tz).distance_to(boss_center) < 24.0:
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

	# 5. Lush Clustered MultiMesh Foliage (cleanly avoids roads, Outpost, village cottages & wilderness cabins!)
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
		if Vector2(px, pz).length() < 27.5 or _is_inside_building_footprint(px, pz) or _is_inside_clear_zones(px, pz, chunk_clear_zones, -1.0):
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
			if terrain.get_trail_mask(x, z, 2.9) > 0.35 or Vector2(x, z).length() < 27.5 or _is_inside_building_footprint(x, z) or _is_inside_clear_zones(x, z, chunk_clear_zones, -1.2):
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


func _is_inside_clear_zones(wx: float, wz: float, zones: Array[Vector3], pad_delta: float = 0.0) -> bool:
	var pt := Vector2(wx, wz)
	for z in zones:
		var rad: float = maxf(2.0, z.z + pad_delta)
		if pt.distance_to(Vector2(z.x, z.y)) < rad:
			return true
	return false


func _is_inside_building_footprint(wx: float, wz: float) -> bool:
	var pt := Vector2(wx, wz)
	for b in _permanent_building_pads:
		if pt.distance_to(Vector2(b.x, b.y)) < b.z:
			return true
	return false


func _is_inside_landmark_clearing(wx: float, wz: float, pad: float = 24.0) -> bool:
	var pt := Vector2(wx, wz)
	if road_network != null and road_network.is_near_any_hub(pt, pad):
		return true
	for b in _permanent_building_pads:
		if pt.distance_to(Vector2(b.x, b.y)) < maxf(pad * 0.72, b.z + 5.0):
			return true
	return false


func _check_player_biome(force: bool) -> void:
	var p: Vector3 = player.global_position
	var p2 := Vector2(p.x, p.z)
	var b_name: String = "Emerald Pine Glade"
	var b_sub: String = "Sunlit Wildwood & Rolling Meadows"

	if p2.length() < 32.0:
		b_name = "Ashenvale Outpost"
		b_sub = "Capital Haven — Tavern, Blacksmith, Herbalist & Bounty Board"
	elif road_network != null:
		var matched_hub: bool = false
		for nd in road_network.nodes:
			var kind: String = str(nd.get("kind", ""))
			if kind == "village":
				var hpos: Vector2 = nd["pos"] as Vector2
				if p2.distance_to(hpos) < 36.0:
					b_name = str(nd["name"])
					b_sub = str(nd["subtitle"])
					matched_hub = true
					break
		if not matched_hub:
			if p.z < -240.0 and absf(p.x) < 460.0:
				b_name = "Shadowed Twisted Grove"
				b_sub = "Ancient Arch Ruins & Corrupted Northern Woods"
			elif p.x > 250.0:
				b_name = "Amber Autumn Ridge"
				b_sub = "Golden Hills, Winding Roads & Cliffside Keeps"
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

	# Two enterable 6m x 6m Medieval Cottages with swinging doors & furnished cozy interiors!
	_build_complete_cottage(Vector3(-13.8, terrain.get_height(-13.8, 1.5), 1.5), 84.0)
	_build_complete_cottage(Vector3(13.8, terrain.get_height(13.8, 1.5), 1.5), -84.0)

	# Grand 2-Story Enterable Ashenvale Tavern & Guildhall (NE edge of Outpost facing the central square!)
	var guildhall: Node3D = VillageArchitecture.build_enterable_guildhall(
		landmarks_root,
		Vector3(14.5, terrain.get_height(14.5, -15.0), -15.0),
		-38.0
	)
	var gh_smoke_a: GPUParticles3D = _make_smoke_particles()
	gh_smoke_a.position = Vector3(3.2, 9.6, -2.0)
	guildhall.add_child(gh_smoke_a)
	var gh_smoke_b: GPUParticles3D = _make_smoke_particles()
	gh_smoke_b.position = Vector3(-3.2, 9.6, -2.0)
	guildhall.add_child(gh_smoke_b)
	# Rewarding Upstairs Loft Treasure Chest inside the 2nd floor of the Guildhall!
	var loft_chest := LootChest.new()
	loft_chest.chest_id = "chest_guildhall_loft"
	loft_chest.chest_title = "Guildmaster's Loft Chest"
	loft_chest.weapon_rewards = PackedStringArray(["sword_c", "spear_a", "wand_a"])
	loft_chest.offhand_rewards = PackedStringArray(["shield_b", "grimoire_b"])
	loft_chest.gold_reward = 75
	loft_chest.potion_reward = 2
	loft_chest.position = Vector3(-1.3, 3.04, -3.10)
	loft_chest.rotation_degrees.y = 0.0
	guildhall.add_child(loft_chest)
	_map_markers.append({
		"name": "Ashenvale Tavern & Guildhall",
		"subtitle": "Enterable 2-Story Inn — Feast Hall, Upstairs Loft & Balcony",
		"kind": "village",
		"pos": Vector2(14.5, -15.0),
	})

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
	var cottage: Node3D = VillageArchitecture.build_enterable_cottage(landmarks_root, origin, yaw_deg, _cottage_theme_idx)
	_cottage_theme_idx += 1
	_permanent_building_pads.append(Vector3(origin.x, origin.z, 5.8))
	var smoke: GPUParticles3D = _make_smoke_particles()
	smoke.position = Vector3(1.8, 6.4, -1.0)
	cottage.add_child(smoke)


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


## Major organic settlements, ruins, keeps, shrines, bonfires, chests & boss arenas across the entire 2,560m kingdom!
func _build_major_world_landmarks() -> void:
	# === 7 ENTERABLE FRONTIER VILLAGES & SETTLEMENTS (Swinging-Door Cottages, Bonfires & Frontier NPCs) ===

	# S1. Willowbrook Farmstead (SSW Meadows)
	var wb: Vector2 = road_network.get_node_pos("willowbrook")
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
	_add_hub_marker("willowbrook")

	# S2. Goldleaf Hamlet (ESE Amber Autumn Ridge)
	var gl: Vector2 = road_network.get_node_pos("goldleaf")
	_build_complete_cottage(Vector3(gl.x - 9.5, terrain.get_height(gl.x - 9.5, gl.y - 9.0), gl.y - 9.0), 22.0)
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
	_add_hub_marker("goldleaf")

	# S3. Sunscar Oasis Post (WNW Badlands Waystation)
	var ss: Vector2 = road_network.get_node_pos("sunscar")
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
	_add_hub_marker("sunscar")

	# S4. Harvest Valley Mill (SE Terraced Farmland)
	var hm: Vector2 = road_network.get_node_pos("harvest_mill")
	_build_complete_cottage(Vector3(hm.x - 7.5, terrain.get_height(hm.x - 7.5, hm.y - 5.0), hm.y - 5.0), 40.0)
	_spawn_sanctuary_bonfire("Harvest Valley Fire", hm.x + 3.5, hm.y + 2.5)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", hm.x - 1.5, hm.y + 5.0, 10.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Carrot.gltf", hm.x + 0.5, hm.y + 6.2, -15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", hm.x + 7.0, hm.y + 5.5, -55.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_torch_post(landmarks_root, hm.x + 6.5, hm.y - 3.0, -90.0)
	_spawn_loot_chest(
		"chest_se_harvest", "Harvest Valley Strongbox",
		Vector2(hm.x + 7.5, hm.y - 6.5), -25.0,
		PackedStringArray(["dagger_b", "bow_b"]), PackedStringArray(["dagger_off"]), 95, 2
	)
	_add_hub_marker("harvest_mill")

	# S5. Briarhollow Logging Camp (NW Timber Settlement — 2 Enterable Cabins + Herbalist + Bonfire!)
	var bh: Vector2 = road_network.get_node_pos("briarhollow")
	_build_complete_cottage(Vector3(bh.x - 10.0, terrain.get_height(bh.x - 10.0, bh.y - 5.0), bh.y - 5.0), 58.0)
	_build_complete_cottage(Vector3(bh.x + 9.5, terrain.get_height(bh.x + 9.5, bh.y + 6.0), bh.y + 6.0), -122.0)
	_spawn_sanctuary_bonfire("Briarhollow Campfire", bh.x, bh.y)
	_place_grounded("res://assets/models/props/Workbench.gltf", bh.x - 4.5, bh.y + 5.5, 18.0, Vector3.ONE, true, Vector3(1.8, 1.0, 0.9))
	_place_grounded("res://assets/models/props/Anvil_Log.gltf", bh.x - 2.6, bh.y + 6.0, 0.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Cauldron.gltf", bh.x + 5.0, bh.y - 4.2, 0.0, Vector3(1.15, 1.15, 1.15), true)
	_place_grounded("res://assets/models/props/Barrel_Holder.gltf", bh.x + 6.8, bh.y - 2.5, -35.0, Vector3.ONE, true)
	_place_torch_post(landmarks_root, bh.x - 5.2, bh.y - 4.0, 45.0)
	_place_torch_post(landmarks_root, bh.x + 5.2, bh.y + 4.5, -135.0)
	_spawn_npc(
		"Bramwell", "Briarhollow Herbalist", Vector3(bh.x + 4.2, 0.0, bh.y - 2.8), -135.0,
		{"body_type": "male", "skin_tone": "light", "hairstyle": "Hair_SimpleParted", "has_beard": true, "hair_color": "#52412e", "outfit": "peasant", "outfit_variant": 2, "show_hood": false, "show_pauldrons": false},
		"staff_a", "", true, false, "NPC_Talk", "alchemy", "Bramwell's Woods Apothecary — Brew Elixirs & Flasks"
	)
	_spawn_loot_chest(
		"chest_briarhollow_camp", "Briarhollow Woodsman Cache",
		Vector2(bh.x - 6.8, bh.y + 7.2), 30.0,
		PackedStringArray(["axe_b", "bow_a"]), PackedStringArray(["shield_wood"]), 75, 2
	)
	_add_hub_marker("briarhollow")

	# S6. Cinderwatch Bastion (NE Highland Watchpost — Enterable Guardhouse + Blacksmith + Bonfire!)
	var cw: Vector2 = road_network.get_node_pos("cinderwatch")
	_build_complete_cottage(Vector3(cw.x + 9.5, terrain.get_height(cw.x + 9.5, cw.y - 6.5), cw.y - 6.5), -50.0)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(cw.x - 8.5, terrain.get_height(cw.x - 8.5, cw.y + 2.0), cw.y + 2.0), 75.0, Vector3(1.5, 1.5, 1.5), false)
	_spawn_sanctuary_bonfire("Cinderwatch Bastion Fire", cw.x, cw.y + 0.5)
	_place_grounded("res://assets/models/props/Anvil.gltf", cw.x - 4.8, cw.y - 4.8, 35.0, Vector3(1.15, 1.15, 1.15), true)
	_place_grounded("res://assets/models/props/WeaponStand.gltf", cw.x - 6.2, cw.y - 3.6, 55.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Banner_1.gltf", cw.x - 6.5, cw.y + 5.8, 35.0, Vector3(1.2, 1.2, 1.2), false)
	_place_grounded("res://assets/models/props/Banner_2.gltf", cw.x + 6.5, cw.y + 5.8, -35.0, Vector3(1.2, 1.2, 1.2), false)
	_place_torch_post(landmarks_root, cw.x - 4.5, cw.y + 5.5, 0.0)
	_place_torch_post(landmarks_root, cw.x + 4.8, cw.y - 5.2, 180.0)
	_spawn_npc(
		"Torga", "Bastion Armsman", Vector3(cw.x - 3.8, 0.0, cw.y - 3.6), 140.0,
		{"body_type": "female", "skin_tone": "dark", "hairstyle": "Hair_BuzzedFemale", "has_beard": false, "hair_color": "#1e1a18", "outfit": "ranger", "outfit_variant": 1, "show_hood": false, "show_pauldrons": true},
		"hammer_b", "", true, false, "NPC_Work", "forge", "Torga's Bastion Forge — Upgrade & Craft Weapons"
	)
	_spawn_loot_chest(
		"chest_cinderwatch_armory", "Cinderwatch Bastion Strongbox",
		Vector2(cw.x + 6.0, cw.y + 7.5), -145.0,
		PackedStringArray(["halberd", "sword_d"]), PackedStringArray(["shield_c"]), 95, 2
	)
	_add_hub_marker("cinderwatch")

	# S7. Redmesa Crossing (SW Canyon Settlement — Enterable Tavern Cabin + Bounty Warden + Bonfire!)
	var rm: Vector2 = road_network.get_node_pos("redmesa")
	_build_complete_cottage(Vector3(rm.x - 9.0, terrain.get_height(rm.x - 9.0, rm.y + 6.0), rm.y + 6.0), 128.0)
	_spawn_sanctuary_bonfire("Redmesa Crossing Hearth", rm.x, rm.y)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", rm.x + 7.5, rm.y - 4.0, -30.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_grounded("res://assets/models/props/Stall_Empty.gltf", rm.x + 4.8, rm.y + 5.2, -145.0, Vector3.ONE, true, Vector3(2.3, 2.1, 1.5))
	_place_grounded("res://assets/models/props/Crate_Metal.gltf", rm.x + 6.8, rm.y + 4.0, 20.0, Vector3.ONE, true)
	_place_torch_post(landmarks_root, rm.x - 5.0, rm.y - 5.5, 45.0)
	_place_torch_post(landmarks_root, rm.x + 5.5, rm.y + 1.5, -90.0)
	_spawn_npc(
		"Kael", "Canyon Warden", Vector3(rm.x + 3.6, 0.0, rm.y + 4.2), -140.0,
		{"body_type": "male", "skin_tone": "dark", "hairstyle": "Hair_Buzzed", "has_beard": true, "hair_color": "#231e1b", "outfit": "ranger", "outfit_variant": 2, "show_hood": true, "show_pauldrons": true},
		"sword_c", "shield_b", true, true, "NPC_Torch", "bounty", "Kael's Frontier Bounty Board — Accept & Claim Quests"
	)
	_spawn_loot_chest(
		"chest_redmesa_post", "Redmesa Waystation Chest",
		Vector2(rm.x - 6.5, rm.y - 7.0), 35.0,
		PackedStringArray(["fist_b", "hammer_b"]), PackedStringArray(["shield_b"]), 90, 2
	)
	_add_hub_marker("redmesa")

	# === 17 DIVERSE NAMED EXPLORATION LANDMARKS ACROSS INNER, MID & OUTER FRONTIERS ===

	# L1. Mossbrook Watchtower (Inner ENE Pass)
	var mb: Vector2 = road_network.get_node_pos("mossbrook_tower")
	_build_stone_watchpost(mb, -35.0, "chest_mossbrook", "Mossbrook Lookout Cache", PackedStringArray(["bow_a", "sword_b"]), PackedStringArray(["shield_wood"]), 55)
	_add_hub_marker("mossbrook_tower")

	# L2. Old Millstone Crossing (Inner SE Arch & Caravan Wreck)
	var om: Vector2 = road_network.get_node_pos("old_millstone")
	var om_y: float = terrain.get_height(om.x, om.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(om.x, om_y - 0.1, om.y), 32.0, Vector3(1.55, 1.55, 1.55), false)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", om.x + 5.2, om.y - 3.5, 62.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", om.x - 4.0, om.y + 3.2, 0.0, Vector3.ONE, true)
	_place_torch_post(landmarks_root, om.x - 3.2, om.y - 2.6, 30.0)
	_spawn_loot_chest("chest_old_millstone", "Millstone Merchant Strongbox", om + Vector2(-4.8, -4.2), 145.0, PackedStringArray(["dagger_a", "axe_a"]), PackedStringArray(["dagger_off"]), 60, 1)
	_add_hub_marker("old_millstone")

	# L3. Shattered Cairn Shrine (Inner WSW Standing Stones)
	var sc: Vector2 = road_network.get_node_pos("shattered_cairn")
	_build_standing_stone_circle(sc, 5, 9.0, false)
	_place_grounded("res://assets/models/props/BookStand.gltf", sc.x, sc.y + 1.8, 0.0, Vector3(1.15, 1.15, 1.15), true)
	_spawn_loot_chest("chest_shattered_cairn", "Shattered Cairn Reliquary", sc + Vector2(3.6, -2.5), -65.0, PackedStringArray(["staff_a", "wand_a"]), PackedStringArray(["grimoire_a"]), 65, 2)
	_add_hub_marker("shattered_cairn")

	# L4. Grovewarden Gatehouse (Inner North Twisted Grove Approach)
	var gw: Vector2 = road_network.get_node_pos("grovewarden_gate")
	_build_stone_watchpost(gw, 10.0, "chest_grovewarden", "Grovewarden Gate Vault", PackedStringArray(["sword_c", "spear_a"]), PackedStringArray(["shield_b"]), 70)
	_add_hub_marker("grovewarden_gate")

	# L5. Whispering Monoliths (Mid NW Standing Stones)
	var nw: Vector2 = road_network.get_node_pos("whispering_monoliths")
	_build_standing_stone_circle(nw, 6, 12.5, false)
	_spawn_loot_chest("chest_nw_monolith", "Whispering Monolith Reliquary", nw + Vector2(0.0, -2.0), 0.0, PackedStringArray(["staff_b", "wand_a"]), PackedStringArray(["grimoire_b"]), 110, 2)
	_add_hub_marker("whispering_monoliths")

	# L6. Suncrest Autumn Keep (Mid NE Fortress)
	var ne: Vector2 = road_network.get_node_pos("suncrest_keep")
	var ne_y: float = terrain.get_height(ne.x, ne.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(ne.x, ne_y - 0.1, ne.y), -35.0, Vector3(1.6, 1.6, 1.6), false)
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", Vector3(ne.x - 4.5, ne_y, ne.y + 3.0), 20.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/props/Banner_1.gltf", Vector3(ne.x + 3.8, ne_y, ne.y + 2.8), -35.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch_post(landmarks_root, ne.x - 2.8, ne.y + 4.0, 0.0)
	_spawn_loot_chest("chest_ne_suncrest", "Suncrest Keep Armory", ne + Vector2(2.5, -4.5), -140.0, PackedStringArray(["halberd", "sword_d", "axe_c"]), PackedStringArray(["shield_c"]), 120, 2)
	_add_hub_marker("suncrest_keep")

	# L7. Redrock Canyon Stronghold (Mid SW Badlands Raider Camp)
	var sw: Vector2 = road_network.get_node_pos("redrock_stronghold")
	var sw_y: float = terrain.get_height(sw.x, sw.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(sw.x, sw_y - 0.1, sw.y), 45.0, Vector3(1.5, 1.5, 1.5), false)
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", sw.x + 6.0, sw.y - 3.5, 25.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_torch_post(landmarks_root, sw.x - 3.8, sw.y + 3.5, 45.0)
	_spawn_loot_chest("chest_sw_canyon", "Redrock Raider Cache", sw + Vector2(-4.5, -4.5), 130.0, PackedStringArray(["fist_a", "hammer_b", "axe_b"]), PackedStringArray(["shield_b"]), 105, 2)
	_add_hub_marker("redrock_stronghold")

	# L8. Greenhollow Abandoned Hamlet (Mid SSE Overgrown Enterable Homestead!)
	var gh: Vector2 = road_network.get_node_pos("greenhollow_ruins")
	_build_complete_cottage(Vector3(gh.x - 5.5, terrain.get_height(gh.x - 5.5, gh.y - 4.0), gh.y - 4.0), 35.0)
	_place_grounded("res://assets/models/village/Prop_WoodenFence_Single.gltf", gh.x + 5.0, gh.y + 4.0, 20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/FarmCrate_Empty.gltf", gh.x + 3.2, gh.y - 3.5, 15.0, Vector3.ONE, true)
	_place_torch_post(landmarks_root, gh.x + 4.8, gh.y + 1.0, -90.0)
	_spawn_loot_chest("chest_greenhollow", "Greenhollow Homestead Chest", gh + Vector2(6.5, -5.0), -125.0, PackedStringArray(["sword_c", "bow_b"]), PackedStringArray(["shield_b"]), 90, 2)
	_add_hub_marker("greenhollow_ruins")

	# L9. Amberfell Winery Ruins (Mid-Far East Vineyard Arches & Cellar)
	var af: Vector2 = road_network.get_node_pos("amberfell_winery")
	_build_stone_watchpost(af, -75.0, "chest_amberfell", "Amberfell Cellar Strongbox", PackedStringArray(["dagger_b", "sword_d"]), PackedStringArray(["dagger_off"]), 115)
	_place_grounded("res://assets/models/props/Barrel_Holder.gltf", af.x - 4.5, af.y - 3.2, 20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Barrel_Apples.gltf", af.x - 3.2, af.y - 4.4, 0.0, Vector3.ONE, true)
	_add_hub_marker("amberfell_winery")

	# L10. Dustwind Caravan Wreck (Mid-Far West Broken Convoy)
	var dw: Vector2 = road_network.get_node_pos("dustwind_wreck")
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", dw.x - 4.2, dw.y - 2.0, 38.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_grounded("res://assets/models/village/Prop_Wagon.gltf", dw.x + 4.8, dw.y + 3.2, -112.0, Vector3.ONE, true, Vector3(2.4, 1.8, 4.0))
	_place_grounded("res://assets/models/props/Crate_Metal.gltf", dw.x + 1.2, dw.y - 4.2, 20.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Banner_2.gltf", dw.x - 2.5, dw.y + 4.5, 0.0, Vector3(1.2, 1.2, 1.2), false)
	_place_torch_post(landmarks_root, dw.x, dw.y + 2.0, 0.0)
	_spawn_loot_chest("chest_dustwind", "Dustwind Caravan Vault", dw + Vector2(5.2, -4.5), -140.0, PackedStringArray(["hammer_b", "fist_b"]), PackedStringArray(["shield_b"]), 110, 2)
	_add_hub_marker("dustwind_wreck")

	# L11. Shadowfen Witch Cabin (Deep NNW Twisted Grove Enterable Hut!)
	var sf: Vector2 = road_network.get_node_pos("shadowfen_hollow")
	_build_complete_cottage(Vector3(sf.x + 4.5, terrain.get_height(sf.x + 4.5, sf.y - 4.0), sf.y - 4.0), -35.0)
	_place_grounded("res://assets/models/props/Cauldron.gltf", sf.x - 3.8, sf.y + 2.8, 0.0, Vector3(1.3, 1.3, 1.3), true)
	_place_grounded("res://assets/models/props/Cage_Small.gltf", sf.x - 5.5, sf.y - 1.5, 25.0, Vector3(1.3, 1.3, 1.3), true)
	_place_torch_post(landmarks_root, sf.x - 2.5, sf.y + 4.5, 0.0)
	_spawn_loot_chest("chest_shadowfen", "Shadowfen Arcane Reliquary", sf + Vector2(-6.0, 4.5), 45.0, PackedStringArray(["staff_b", "wand_a"]), PackedStringArray(["grimoire_b"]), 125, 2)
	_add_hub_marker("shadowfen_hollow")

	# L12. Starfall Meadow Shrine (Mid-Far SSW Standing Stones + Sanctuary Bonfire!)
	var st: Vector2 = road_network.get_node_pos("starfall_shrine")
	_spawn_sanctuary_bonfire("Starfall Shrine Fire", st.x, st.y)
	_build_standing_stone_circle(st, 5, 10.0, false)
	_spawn_loot_chest("chest_starfall", "Starfall Meadow Reliquary", st + Vector2(5.2, -3.5), -55.0, PackedStringArray(["spear_a", "sword_d"]), PackedStringArray(["grimoire_a"]), 105, 2)
	_add_hub_marker("starfall_shrine")

	# L13. Ironridge Quarry Camp (Far ESE Quarry + Sanctuary Bonfire!)
	var iq: Vector2 = road_network.get_node_pos("ironridge_quarry")
	_spawn_sanctuary_bonfire("Ironridge Quarry Fire", iq.x, iq.y)
	_build_stone_watchpost(iq + Vector2(6.5, -5.5), -125.0, "chest_ironridge", "Ironridge Quarry Vault", PackedStringArray(["axe_c", "hammer_b"]), PackedStringArray(["shield_c"]), 130)
	_place_grounded("res://assets/models/props/Crate_Metal.gltf", iq.x - 5.5, iq.y + 3.5, 15.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Pickaxe_Bronze.gltf", iq.x - 4.2, iq.y + 3.2, 45.0, Vector3(1.2, 1.2, 1.2), false)
	_add_hub_marker("ironridge_quarry")

	# L14. Deep Southern Elder Shrine (Outer South Pine Sanctuary + Bonfire!)
	var sr: Vector2 = road_network.get_node_pos("elder_grove")
	_spawn_sanctuary_bonfire("Elder Grove Shrine", sr.x, sr.y)
	_build_standing_stone_circle(sr, 5, 9.8, false)
	_spawn_loot_chest("chest_south_shrine", "Elder Wildwood Reliquary", sr + Vector2(5.5, -3.0), -60.0, PackedStringArray(["spear_a", "sword_c"]), PackedStringArray(["grimoire_a", "shield_wood"]), 115, 2)
	_add_hub_marker("elder_grove")

	# L15. Highland Sovereign Arch (Far East Citadel Arch)
	var he: Vector2 = road_network.get_node_pos("highland_sovereign")
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(he.x, terrain.get_height(he.x, he.y) - 0.1, he.y), 90.0, Vector3(1.75, 1.75, 1.75), false)
	_place_torch_post(landmarks_root, he.x - 4.0, he.y - 3.5, 90.0)
	_place_torch_post(landmarks_root, he.x - 4.0, he.y + 3.5, 90.0)
	_spawn_loot_chest("chest_far_east_sovereign", "Highland Sovereign Vault", he + Vector2(4.5, 0.0), -90.0, PackedStringArray(["hammer_c", "axe_c"]), PackedStringArray(["shield_c"]), 155, 3)
	_add_hub_marker("highland_sovereign")

	# L16. Sunken Dune Temple (Far WNW Sandstone Temple + Sanctuary Bonfire!)
	var sd: Vector2 = road_network.get_node_pos("sunken_dune_temple")
	_spawn_sanctuary_bonfire("Sunken Temple Fire", sd.x, sd.y)
	_build_standing_stone_circle(sd, 6, 11.5, true)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(sd.x, terrain.get_height(sd.x, sd.y - 7.0) - 0.1, sd.y - 7.0), 0.0, Vector3(1.6, 1.6, 1.6), false)
	_spawn_loot_chest("chest_sunken_temple", "Sunken Dune Reliquary", sd + Vector2(5.5, 3.5), -135.0, PackedStringArray(["sword_e", "fist_b"]), PackedStringArray(["shield_c"]), 150, 3)
	_add_hub_marker("sunken_dune_temple")

	# L17. Frostpine Ridge Lookout (Far NNE High Lookout + Sanctuary Bonfire!)
	var fp: Vector2 = road_network.get_node_pos("frostpine_lookout")
	_spawn_sanctuary_bonfire("Frostpine Lookout Fire", fp.x, fp.y)
	_build_stone_watchpost(fp + Vector2(-6.0, -5.5), 40.0, "chest_frostpine", "Frostpine Summit Vault", PackedStringArray(["halberd", "staff_b"]), PackedStringArray(["grimoire_b"]), 145)
	_add_hub_marker("frostpine_lookout")

	# === 3 EPIC BIOME BOSS ARENAS (with Reliquary Vaults & Rematch Shrines) ===

	# B1. Overgrown Arch Ruins — Thornhide
	var b1: Vector2 = road_network.get_node_pos("boss_thornhide")
	var ruin_origin := Vector3(b1.x, terrain.get_height(b1.x, b1.y) - 0.1, b1.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", ruin_origin, 0.0, Vector3(1.6, 1.6, 1.6), false)
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(-4.2, 0.0, 0.5), 18.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", ruin_origin + Vector3(4.2, 0.0, 0.5), -18.0, Vector3(1.3, 1.3, 1.3), true, Vector3(2.4, 3.0, 0.8))
	_place_in(landmarks_root, "res://assets/models/village/Prop_Vine1.gltf", ruin_origin + Vector3(-2.6, 0.4, 0.9), 0.0, Vector3(1.3, 1.3, 1.3), false)
	_place_in(landmarks_root, "res://assets/models/village/Prop_Vine4.gltf", ruin_origin + Vector3(2.6, 0.4, 0.9), 180.0, Vector3(1.3, 1.3, 1.3), false)
	_place_torch_post(landmarks_root, b1.x - 3.2, b1.y + 2.2, 0.0)
	_place_torch_post(landmarks_root, b1.x + 3.2, b1.y + 2.2, 0.0)
	_spawn_loot_chest("chest_ruins_reliquary", "Ancient Ruins Reliquary", b1 + Vector2(4.8, 2.0), -35.0, PackedStringArray(["dagger_b", "wand_a", "staff_b"]), PackedStringArray(["shield_c", "grimoire_b"]), 100, 2)
	_map_markers.append({
		"name": "Overgrown Arch Ruins (Thornhide)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_thornhide") else "Boss Arena: Thornhide, Puglin Warlord & Reliquary Chest",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_thornhide") else "boss",
		"boss_id": "boss_thornhide",
		"pos": b1,
	})

	# B2. Badlands Mesa Arena — Skarok
	var b2: Vector2 = road_network.get_node_pos("boss_skarok")
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var rx: float = b2.x + cos(ang) * 16.5
		var rz: float = b2.y + sin(ang) * 16.5
		var m_rock: Node3D = _place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_2.gltf", Vector3(rx, terrain.get_height(rx, rz) - 0.5, rz), rad_to_deg(ang), Vector3(3.2, 4.4, 3.2), true, Vector3.ZERO, "convex")
		if _desert_rock_tex != null:
			_override_albedo_texture(m_rock, _desert_rock_tex)
		_place_torch_post(landmarks_root, b2.x + cos(ang) * 12.0, b2.y + sin(ang) * 12.0, rad_to_deg(ang))
	_map_markers.append({
		"name": "Badlands Mesa Arena (Skarok)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_skarok") else "Boss Arena: Skarok, Badlands Ironcrusher",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_skarok") else "boss",
		"boss_id": "boss_skarok",
		"pos": b2,
	})

	# B3. Cinderlord Sanctuary — Malakor
	var b3: Vector2 = road_network.get_node_pos("boss_malakor")
	for k in 6:
		var ang: float = float(k) * TAU / 6.0
		var bx: float = b3.x + cos(ang) * 17.0
		var bz: float = b3.y + sin(ang) * 17.0
		_place_in(landmarks_root, "res://assets/models/nature/Rock_Medium_2.gltf", Vector3(bx, terrain.get_height(bx, bz) - 0.5, bz), rad_to_deg(ang), Vector3(3.6, 5.0, 3.6), true, Vector3.ZERO, "convex")
		_place_torch_post(landmarks_root, b3.x + cos(ang) * 12.0, b3.y + sin(ang) * 12.0, rad_to_deg(ang) + 180.0)
	_spawn_loot_chest("chest_boss_sanctuary", "Cinderlord Legendary Vault", b3 + Vector2(0.0, -10.0), 0.0, PackedStringArray(["sword_e", "axe_c", "hammer_c"]), PackedStringArray(["shield_c"]), 180, 3)
	_map_markers.append({
		"name": "Cinderlord Sanctuary (Malakor)",
		"subtitle": "Boss Cleared — Shrine Rematch Available" if GameManager.is_boss_defeated("boss_malakor") else "Final Boss Arena: Malakor, Cinderlord of the Grove",
		"kind": "boss_cleared" if GameManager.is_boss_defeated("boss_malakor") else "boss",
		"boss_id": "boss_malakor",
		"pos": b3,
	})

	# Frontier Modular Architecture Showcases anchored beside Goldleaf, Willowbrook & Suncrest Keep!
	var sc_gl: Vector2 = gl + Vector2(22.0, 14.0)
	var sc_wb: Vector2 = wb + Vector2(22.0, 14.0)
	var sc_ne: Vector2 = ne + Vector2(22.0, -10.0)
	VillageArchitecture.build_frontier_architecture_showcase(landmarks_root, terrain, sc_gl, sc_wb, sc_ne)
	_permanent_building_pads.append(Vector3(sc_gl.x, sc_gl.y, 9.5))
	_permanent_building_pads.append(Vector3(sc_wb.x, sc_wb.y, 11.0))
	_permanent_building_pads.append(Vector3(sc_ne.x, sc_ne.y, 26.0))


func _add_hub_marker(node_id: String) -> void:
	var nd: Dictionary = road_network.get_node_by_id(node_id)
	if nd.is_empty():
		return
	_map_markers.append({
		"name": str(nd["name"]),
		"subtitle": str(nd["subtitle"]),
		"kind": str(nd["kind"]),
		"pos": nd["pos"] as Vector2,
	})


func _build_stone_watchpost(
	center: Vector2,
	yaw_deg: float,
	chest_id: String,
	chest_title: String,
	weapons: PackedStringArray,
	offhands: PackedStringArray,
	gold_amt: int
) -> void:
	var cy: float = terrain.get_height(center.x, center.y)
	_place_in(landmarks_root, "res://assets/models/village/Wall_Arch.gltf", Vector3(center.x, cy - 0.1, center.y), yaw_deg, Vector3(1.5, 1.5, 1.5), false)
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", Vector3(center.x - 3.6, cy, center.y + 2.4), yaw_deg + 25.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.3, 2.9, 0.8))
	_place_in(landmarks_root, "res://assets/models/village/Wall_UnevenBrick_Straight.gltf", Vector3(center.x + 3.6, cy, center.y - 2.4), yaw_deg - 25.0, Vector3(1.25, 1.25, 1.25), true, Vector3(2.3, 2.9, 0.8))
	_place_grounded("res://assets/models/props/WeaponStand.gltf", center.x - 2.4, center.y - 2.8, yaw_deg + 40.0, Vector3.ONE, true)
	_place_grounded("res://assets/models/props/Banner_1.gltf", center.x + 3.2, center.y + 2.6, yaw_deg, Vector3(1.2, 1.2, 1.2), false)
	_place_torch_post(landmarks_root, center.x - 2.2, center.y + 3.4, yaw_deg)
	_spawn_loot_chest(chest_id, chest_title, center + Vector2(2.8, -3.5), yaw_deg + 180.0, weapons, offhands, gold_amt, 2)


func _build_standing_stone_circle(center: Vector2, count: int, radius: float, desert_tint: bool) -> void:
	for k in count:
		var ang: float = float(k) * TAU / float(maxi(1, count))
		var rx: float = center.x + cos(ang) * radius
		var rz: float = center.y + sin(ang) * radius
		var rock_m: String = "res://assets/models/nature/Rock_Medium_1.gltf" if k % 2 == 0 else "res://assets/models/nature/Rock_Medium_3.gltf"
		var rn: Node3D = _place_in(landmarks_root, rock_m, Vector3(rx, terrain.get_height(rx, rz) - 0.35, rz), rad_to_deg(ang), Vector3(2.1, 3.4, 2.1), true, Vector3.ZERO, "convex")
		if desert_tint and _desert_rock_tex != null:
			_override_albedo_texture(rn, _desert_rock_tex)
		if k % 2 == 0:
			_place_torch_post(landmarks_root, center.x + cos(ang) * (radius - 3.2), center.y + sin(ang) * (radius - 3.2), rad_to_deg(ang))


## Spawns 58 organically randomized Bestiary camps across ALL 4 biomes & outer frontiers + 3 Boss Arenas!
func _spawn_world_enemies_and_bosses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61291

	var boss_positions: Array[Vector2] = [
		road_network.get_node_pos("boss_thornhide"),
		road_network.get_node_pos("boss_skarok"),
		road_network.get_node_pos("boss_malakor"),
	]
	var placed_camps: Array[Vector2] = []

	# Jittered organic Poisson scattering across the full playable 2,000m basin (58 diverse Bestiary camps!)
	for _attempt in 900:
		if placed_camps.size() >= 58:
			break
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf_range(0.012, 1.0)) * 965.0
		if dist < 84.0:
			continue
		var pt := Vector2(cos(ang) * dist, sin(ang) * dist)
		if road_network.is_near_safe_zone(pt, 18.0):
			continue
		var too_close: bool = false
		for bp in boss_positions:
			if pt.distance_to(bp) < 52.0:
				too_close = true
				break
		if too_close:
			continue
		for cp in placed_camps:
			if pt.distance_to(cp) < 88.0:
				too_close = true
				break
		if too_close:
			continue
		if terrain.get_trail_mask(pt.x, pt.y, 6.0) > 0.35:
			continue
		var nrm: Vector3 = terrain.get_terrain_normal(pt.x, pt.y)
		if (1.0 - clampf(nrm.y, 0.0, 1.0)) > 0.30:
			continue

		placed_camps.append(pt)
		var squad: PackedStringArray = _pick_biome_squad(pt, dist, rng)
		_spawn_enemy_camp(pt, squad)

	# 3 Biome Boss Arenas with Permanent Clear + Optional Rematch Shrines!
	var b1: Vector2 = road_network.get_node_pos("boss_thornhide")
	_spawn_boss_arena("boss_thornhide", "boss_thornhide", "Thornhide", b1 + Vector2(0.0, -9.0), b1 + Vector2(-5.0, 4.0))
	var b2: Vector2 = road_network.get_node_pos("boss_skarok")
	_spawn_boss_arena("boss_skarok", "boss_skarok", "Skarok", b2, b2 + Vector2(14.0, -5.5))
	var b3: Vector2 = road_network.get_node_pos("boss_malakor")
	_spawn_boss_arena("boss_malakor", "boss_malakor", "Malakor", b3, b3 + Vector2(0.0, 13.5))


func _pick_biome_squad(pt: Vector2, dist: float, rng: RandomNumberGenerator) -> PackedStringArray:
	var w: Color = terrain.get_biome_weights(pt.x, pt.y)
	var veteran: bool = dist > 520.0
	if pt.y < -230.0 and absf(pt.x) < 460.0:
		# Shadowed Twisted Grove
		var grove_pools: Array[PackedStringArray] = [
			PackedStringArray(["ember_imp", "astral_imp", "puglin_brute"]),
			PackedStringArray(["astral_imp", "astral_imp", "forest_imp"]),
			PackedStringArray(["ember_imp", "ember_imp", "astral_imp", "puglin_brute"]),
		]
		return grove_pools[2 if veteran else rng.randi_range(0, 1)]
	if w.b > 0.45:
		# Sunbleached Badlands
		var bad_pools: Array[PackedStringArray] = [
			PackedStringArray(["puglin_brute", "puglin_marksman", "puglin_scout"]),
			PackedStringArray(["puglin_brute", "ember_imp", "puglin_marksman"]),
			PackedStringArray(["puglin_brute", "puglin_brute", "ember_imp", "puglin_marksman"]),
		]
		return bad_pools[2 if veteran else rng.randi_range(0, 1)]
	if w.g > 0.45:
		# Amber Autumn Ridge
		var aut_pools: Array[PackedStringArray] = [
			PackedStringArray(["puglin_scout", "puglin_marksman", "forest_imp"]),
			PackedStringArray(["puglin_marksman", "puglin_marksman", "puglin_brute"]),
			PackedStringArray(["puglin_brute", "puglin_marksman", "astral_imp", "puglin_scout"]),
		]
		return aut_pools[2 if veteran else rng.randi_range(0, 1)]
	# Emerald Pine Glade
	var em_pools: Array[PackedStringArray] = [
		PackedStringArray(["puglin_scout", "puglin_scout", "forest_imp"]),
		PackedStringArray(["forest_imp", "forest_imp", "puglin_scout"]),
		PackedStringArray(["puglin_scout", "puglin_marksman", "puglin_brute"]),
	]
	return em_pools[2 if veteran else rng.randi_range(0, 1)]


## Spawns 30 non-interactable living travelers walking REAL randomized road splines between towns & shrines
## (every traveler actively steers & jogs away from any monster within 28m and lights a torch at night!).
func _spawn_traveling_npcs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40933

	var names_m: PackedStringArray = ["Bram", "Caelum", "Dorian", "Alden", "Gideon", "Theron", "Marcus", "Pip", "Fenn", "Hal", "Rowen", "Cedric", "Oswin", "Toby", "Gareth"]
	var names_f: PackedStringArray = ["Talia", "Freya", "Nyx", "Lyra", "Sera", "Isolde", "Wren", "Zara", "Maren", "Elise", "Nora", "Briar", "Astrid", "claire", "Linnea"]
	var roles: PackedStringArray = [
		"Trade Courier", "Wildwood Pilgrim", "Wayfarer Bard", "Frontier Scout",
		"Amber Cartographer", "Herb Gatherer", "Traveling Merchant", "Meadow Runner",
		"Caravan Guide", "Relic Seeker", "Roadside Peddler", "Botanist",
	]
	var hair_m: PackedStringArray = ["Hair_SimpleParted", "Hair_Buzzed", "Hair_Long"]
	var hair_f: PackedStringArray = ["Hair_Long", "Hair_Buns", "Hair_BuzzedFemale"]
	var hair_cols: PackedStringArray = ["#4a3321", "#8c3520", "#1d1d22", "#d4a84e", "#6b4c32", "#3d2817", "#a04824", "#7a3b1e"]
	var weapons: PackedStringArray = ["staff_a", "bow_a", "dagger_a", "sword_a", "axe_a", "sword_b", "spear_a", ""]

	# 22 Road Travelers following genuine randomized multi-hop curved paths across the whole kingdom!
	var safe_starts: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 15, 16, 19, 20, 21, 23, 24]
	for idx in 22:
		var is_female: bool = (idx % 2 == 1)
		var start_hub: int = safe_starts[idx % safe_starts.size()]
		var route_pts: Array[Vector2] = road_network.build_traveler_route(rng, start_hub, rng.randi_range(2, 4))
		var t_name: String = names_f[(idx / 2) % names_f.size()].capitalize() if is_female else names_m[(idx / 2) % names_m.size()]
		var is_ranger: bool = (idx % 3 == 1)
		var prof: Dictionary = {
			"body_type": "female" if is_female else "male",
			"skin_tone": "dark" if (idx % 3 == 2) else "light",
			"hairstyle": hair_f[idx % hair_f.size()] if is_female else hair_m[idx % hair_m.size()],
			"has_beard": (not is_female) and (idx % 2 == 0),
			"hair_color": hair_cols[idx % hair_cols.size()],
			"outfit": "ranger" if is_ranger else "peasant",
			"outfit_variant": 1 if (idx % 2 == 0) else 2,
			"show_hood": is_ranger and (idx % 2 == 0),
			"show_pauldrons": is_ranger and (idx % 2 == 1),
		}
		var start_wp: int = rng.randi_range(0, maxi(0, route_pts.size() - 1))
		var t := TravelingNPC.new()
		t.configure(t_name, roles[idx % roles.size()], prof, weapons[idx % weapons.size()], "", route_pts, terrain, start_wp)
		landmarks_root.add_child(t)

	# 8 Cozy Village Promenade Strollers (1 walking inside Outpost + 1 inside each of the 7 settlements!)
	var village_ids: PackedStringArray = ["outpost", "willowbrook", "goldleaf", "sunscar", "harvest_mill", "briarhollow", "cinderwatch", "redmesa"]
	var village_roles: PackedStringArray = ["Outpost Townsfolk", "Willowbrook Villager", "Goldleaf Trader", "Oasis Guide", "Valley Miller", "Lumberhand", "Bastion Watch", "Canyon Settler"]
	for vi in village_ids.size():
		var vp: Vector2 = road_network.get_node_pos(village_ids[vi])
		var loop_pts: Array[Vector2] = [
			vp + Vector2(-9.5, -7.5),
			vp + Vector2(9.5, -7.0),
			vp + Vector2(9.0, 9.0),
			vp + Vector2(-9.0, 8.5),
		]
		var is_f: bool = (vi % 2 == 1)
		var prof: Dictionary = {
			"body_type": "female" if is_f else "male",
			"skin_tone": "dark" if (vi % 3 == 0) else "light",
			"hairstyle": hair_f[vi % hair_f.size()] if is_f else hair_m[vi % hair_m.size()],
			"has_beard": (not is_f) and (vi % 2 == 0),
			"hair_color": hair_cols[(vi + 3) % hair_cols.size()],
			"outfit": "peasant",
			"outfit_variant": 1 if (vi % 2 == 0) else 2,
			"show_hood": false,
			"show_pauldrons": false,
		}
		var t := TravelingNPC.new()
		var vn: String = names_f[(vi + 7) % names_f.size()].capitalize() if is_f else names_m[(vi + 7) % names_m.size()]
		t.configure(vn, village_roles[vi], prof, "", "", loop_pts, terrain, vi % 4)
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

	# Glowing flame core inside the torch brazier cup (shared SphereMesh + shadow off!)
	if _shared_torch_flame == null:
		_shared_torch_flame = SphereMesh.new()
		_shared_torch_flame.radius = 0.10
		_shared_torch_flame.height = 0.24
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.82, 0.28)
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.56, 0.12)
		fm.emission_energy_multiplier = 4.5
		_shared_torch_flame.material = fm
	var flame := MeshInstance3D.new()
	flame.mesh = _shared_torch_flame
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.set_meta("tight_vis_range", 95.0)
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
	if _shared_smoke_proc == null:
		_shared_smoke_proc = ParticleProcessMaterial.new()
		_shared_smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_shared_smoke_proc.emission_sphere_radius = 0.22
		_shared_smoke_proc.direction = Vector3(0.2, 1.0, 0.1)
		_shared_smoke_proc.spread = 15.0
		_shared_smoke_proc.initial_velocity_min = 0.9
		_shared_smoke_proc.initial_velocity_max = 1.5
		_shared_smoke_proc.gravity = Vector3(0.15, 0.1, 0.0)
		_shared_smoke_proc.scale_min = 0.8
		_shared_smoke_proc.scale_max = 2.2
	if _shared_smoke_quad == null:
		_shared_smoke_quad = QuadMesh.new()
		_shared_smoke_quad.size = Vector2(0.75, 0.75)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = _make_soft_circle_tex()
		mat.albedo_color = Color(0.78, 0.80, 0.84, 0.30)
		_shared_smoke_quad.material = mat
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 3.8
	p.process_material = _shared_smoke_proc
	p.draw_pass_1 = _shared_smoke_quad
	p.visibility_range_end = 95.0
	p.visibility_range_end_margin = 16.0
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
						var key: String = str(sm.albedo_texture.get_rid().get_id()) + "|" + tint.to_html()
						var sh: ShaderMaterial = _foliage_mat_cache.get(key, null) as ShaderMaterial
						if sh == null:
							sh = ShaderMaterial.new()
							sh.shader = _foliage_shader
							sh.set_shader_parameter("leaf_texture", sm.albedo_texture)
							sh.set_shader_parameter("color_top", tint)
							sh.set_shader_parameter("color_bottom", tint.darkened(0.38))
							sh.set_shader_parameter("wind_strength", 0.085)
							_foliage_mat_cache[key] = sh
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
				var key: String = str(mat.get_rid().get_id()) + "|" + str(tex.get_rid().get_id())
				var cached_m: StandardMaterial3D = _desert_rock_mat_cache.get(key, null) as StandardMaterial3D
				if cached_m == null:
					cached_m = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					cached_m.albedo_texture = tex
					_desert_rock_mat_cache[key] = cached_m
				mi.set_surface_override_material(surf, cached_m)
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
