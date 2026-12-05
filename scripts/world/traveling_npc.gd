class_name TravelingNPC
extends Node3D
## Non-interactable living traveler patrolling roads, ring routes, and frontier hamlets.
## - Uses ModularCharacterRig (varied Peasant/Ranger outfits, hairstyles & sheathed travel gear)
## - Actively detects nearby living monsters (enemies group) and steers/jogs cleanly away!
## - Automatically lights a handheld torch at dusk/night for cozy living-world atmosphere
## - Sleeps rig & physics beyond 115m while still advancing virtually along its route (zero FPS hit!).

const RIG_SCENE := preload("res://scenes/character/modular_character_rig.tscn")
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

const SLEEP_DISTANCE := 115.0
const LABEL_DISTANCE := 26.0
const MONSTER_AVOID_RADIUS := 28.0
const MONSTER_PANIC_RADIUS := 16.0

var npc_name: String = "Traveler"
var npc_role: String = "Wayfarer"
var profile: Dictionary = {}
var weapon_id: String = ""
var offhand_id: String = ""
var walk_speed: float = 1.95
var flee_speed: float = 4.65
var terrain_ref: StylizedTerrain = null
var waypoints: Array[Vector2] = []

var _rig: ModularCharacterRig = null
var _label: Label3D = null
var _wp_idx: int = 0
var _pause_timer: float = 0.0
var _check_timer: float = 0.0
var _monster_scan_timer: float = 0.0
var _torch_check_timer: float = 0.0
var _avoid_vec := Vector2.ZERO
var _is_avoiding: bool = false
var _is_sleeping: bool = false
var _facing_yaw: float = 0.0


func configure(
	p_name: String,
	p_role: String,
	p_profile: Dictionary,
	p_weapon: String,
	p_offhand: String,
	p_waypoints: Array[Vector2],
	p_terrain: StylizedTerrain,
	start_wp_idx: int = 0
) -> void:
	npc_name = p_name
	npc_role = p_role
	profile = p_profile
	weapon_id = p_weapon
	offhand_id = p_offhand
	waypoints = p_waypoints
	terrain_ref = p_terrain
	if not waypoints.is_empty():
		_wp_idx = start_wp_idx % waypoints.size()


func _ready() -> void:
	add_to_group("traveling_npcs")
	_check_timer = randf_range(0.05, 0.45)
	_monster_scan_timer = randf_range(0.05, 0.25)
	_torch_check_timer = randf_range(0.2, 1.4)

	if not waypoints.is_empty():
		var sp: Vector2 = waypoints[_wp_idx]
		var sy: float = terrain_ref.get_height(sp.x, sp.y) if terrain_ref != null else 0.0
		global_position = Vector3(sp.x, sy, sp.y)
		_wp_idx = (_wp_idx + 1) % waypoints.size()

	_rig = RIG_SCENE.instantiate() as ModularCharacterRig
	add_child(_rig)
	_rig.apply_profile(profile, weapon_id, offhand_id)
	_rig.set_weapons_sheathed(true)
	_rig.set_locomotion_speed(0.0)

	_label = Label3D.new()
	_label.text = "%s\n<%s>" % [npc_name, npc_role]
	_label.position = Vector3(0.0, 2.15, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(0.92, 0.94, 0.84, 0.90)
	_label.outline_modulate = Color(0.06, 0.05, 0.07, 1.0)
	_label.outline_size = 7
	_label.font_size = 20
	_label.pixel_size = 0.0058
	_label.visible = false
	if ResourceLoader.exists(ALAGARD_PATH):
		_label.font = load(ALAGARD_PATH) as Font
	add_child(_label)


func _process(delta: float) -> void:
	if waypoints.is_empty():
		return

	# 1. Distance sleep culling & proximity label check (~2 Hz)
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.45
		var p_dist: float = _distance_to_player()
		var want_sleep: bool = p_dist > SLEEP_DISTANCE
		if want_sleep != _is_sleeping:
			_is_sleeping = want_sleep
			if _rig != null:
				_rig.visible = not _is_sleeping
		if _label != null:
			_label.visible = (not _is_sleeping) and (p_dist <= LABEL_DISTANCE)

	# 2. Virtually advance sleeping travelers cheaply so the world stays alive everywhere!
	if _is_sleeping:
		_advance_virtual(delta)
		return

	# 3. Night-time lantern/torch toggle (~0.4 Hz)
	_torch_check_timer -= delta
	if _torch_check_timer <= 0.0:
		_torch_check_timer = 2.4
		_sync_night_torch()

	# 4. Active Monster Avoidance scan (~4 Hz)
	_monster_scan_timer -= delta
	if _monster_scan_timer <= 0.0:
		_monster_scan_timer = 0.25
		_scan_nearby_monsters()

	# 5. Pause gently at safe stops unless evading a monster
	if _pause_timer > 0.0 and not _is_avoiding:
		_pause_timer -= delta
		if _rig != null:
			_rig.set_locomotion_speed(0.0)
		return

	# 6. Compute desired movement direction along route blended with Monster Avoidance!
	var cur_xz := Vector2(global_position.x, global_position.z)
	var tgt_xz: Vector2 = waypoints[_wp_idx]
	var to_wp: Vector2 = tgt_xz - cur_xz
	if to_wp.length() < 3.2:
		_wp_idx = (_wp_idx + 1) % waypoints.size()
		if not _is_avoiding and randf() < 0.28:
			_pause_timer = randf_range(1.6, 3.8)
			if _rig != null:
				_rig.set_locomotion_speed(0.0)
			return
		tgt_xz = waypoints[_wp_idx]
		to_wp = tgt_xz - cur_xz

	var desired_dir: Vector2 = to_wp.normalized() if to_wp.length_squared() > 0.001 else Vector2.UP
	var move_spd: float = walk_speed
	if _is_avoiding and _avoid_vec.length_squared() > 0.001:
		# Strongly steer away from any monster threat and jog briskly until safe!
		desired_dir = (desired_dir * 0.22 + _avoid_vec.normalized() * 1.15).normalized()
		move_spd = flee_speed
		# If our target waypoint itself sits near a monster, skip to the next waypoint cleanly!
		if _is_point_near_monster(tgt_xz, 22.0) and waypoints.size() > 2:
			_wp_idx = (_wp_idx + 1) % waypoints.size()

	# Keep inside walkable world bounds
	if terrain_ref != null:
		var lim: float = terrain_ref.terrain_size.x * 0.45
		var next_xz: Vector2 = cur_xz + desired_dir * move_spd * delta
		next_xz.x = clampf(next_xz.x, -lim, lim)
		next_xz.y = clampf(next_xz.y, -lim, lim)
		var next_y: float = terrain_ref.get_height(next_xz.x, next_xz.y)
		global_position = Vector3(next_xz.x, next_y, next_xz.y)
	else:
		var next_xz_f: Vector2 = cur_xz + desired_dir * move_spd * delta
		global_position = Vector3(next_xz_f.x, global_position.y, next_xz_f.y)

	# Smooth facing rotation & stride-matched locomotion animation!
	var target_yaw: float = atan2(-desired_dir.x, -desired_dir.y)
	_facing_yaw = lerp_angle(_facing_yaw, target_yaw, clampf(delta * 6.5, 0.0, 1.0))
	if _rig != null:
		_rig.rotation.y = _facing_yaw
		_rig.set_locomotion_speed(0.72 if _is_avoiding else 0.36)


func _advance_virtual(delta: float) -> void:
	var cur_xz := Vector2(global_position.x, global_position.z)
	var tgt_xz: Vector2 = waypoints[_wp_idx]
	var next_xz: Vector2 = cur_xz.move_toward(tgt_xz, walk_speed * delta)
	if next_xz.distance_to(tgt_xz) < 2.5:
		_wp_idx = (_wp_idx + 1) % waypoints.size()
	var ny: float = terrain_ref.get_height(next_xz.x, next_xz.y) if terrain_ref != null else global_position.y
	global_position = Vector3(next_xz.x, ny, next_xz.y)


func _scan_nearby_monsters() -> void:
	var my_xz := Vector2(global_position.x, global_position.z)
	var repel := Vector2.ZERO
	var threat_found: bool = false
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("enemies"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var ep: Vector3 = (n as Node3D).global_position
		var diff := Vector2(my_xz.x - ep.x, my_xz.y - ep.z)
		var dist: float = diff.length()
		if dist < MONSTER_AVOID_RADIUS and dist > 0.05:
			threat_found = true
			var strength: float = clampf((MONSTER_AVOID_RADIUS - dist) / MONSTER_AVOID_RADIUS, 0.15, 1.0)
			if dist < MONSTER_PANIC_RADIUS:
				strength *= 1.85
			repel += diff.normalized() * strength
	_is_avoiding = threat_found
	_avoid_vec = repel


func _is_point_near_monster(pt: Vector2, radius: float) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for n in tree.get_nodes_in_group("enemies"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var ep: Vector3 = (n as Node3D).global_position
		if pt.distance_to(Vector2(ep.x, ep.z)) < radius:
			return true
	return false


func _sync_night_torch() -> void:
	if _rig == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var ow: Node = tree.get_first_node_in_group("open_world")
	if ow == null or not ow.has_method("get_time_of_day"):
		return
	var tod: float = float(ow.call("get_time_of_day"))
	var want_torch: bool = (tod < 0.24 or tod > 0.74)
	if _rig.is_torch_enabled() != want_torch:
		_rig.toggle_torch()


func _distance_to_player() -> float:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 9999.0
	var p: Node = tree.get_first_node_in_group("player")
	if p is Node3D and is_instance_valid(p):
		return global_position.distance_to((p as Node3D).global_position)
	return 9999.0
