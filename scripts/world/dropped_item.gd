class_name DroppedItem
extends Node3D
## Rendered 3D world pickup created when the player drops any weapon, shield, grimoire,
## potion, or crafting material from Inventory to reduce Carrying Weight.
## Renders the actual 3D GLTF mesh on the ground and despawns after 10 minutes (600s) if uncollected.

const DESPAWN_SECONDS := 600.0
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

static var _packed_cache: Dictionary = {}

var _payload: Dictionary = {}
var _remaining_time: float = DESPAWN_SECONDS
var _age: float = 0.0
var _vel := Vector3.ZERO
var _ground_y: float = 0.0
var _settled: bool = false
var _mesh_pivot: Node3D = null
var _label: Label3D = null
var _light: OmniLight3D = null


static func spawn(world_parent: Node, start_pos: Vector3, toss_dir: Vector3, payload: Dictionary) -> DroppedItem:
	if world_parent == null or payload.is_empty():
		return null
	var item := DroppedItem.new()
	world_parent.add_child(item)
	item.global_position = start_pos
	item._setup(toss_dir, payload)
	return item


func _setup(toss_dir: Vector3, payload: Dictionary) -> void:
	add_to_group("interactables")
	add_to_group("dropped_items")
	_payload = payload.duplicate(true)
	_remaining_time = DESPAWN_SECONDS

	var flat_dir := Vector3(toss_dir.x, 0.0, toss_dir.z)
	if flat_dir.length_squared() < 0.01:
		flat_dir = Vector3.FORWARD
	else:
		flat_dir = flat_dir.normalized()

	# Estimate landing height cleanly for both sculpted OpenWorld terrain & flat TutorialWorld!
	var approx_land: Vector3 = global_position + flat_dir * 1.45
	_ground_y = _sample_ground_y(approx_land.x, approx_land.z, global_position.y - 0.9)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var mpath: String = str(_payload.get("model", "res://assets/models/props/Pouch_Large.gltf"))
	var sc: float = float(_payload.get("scale", 1.2))
	var glow_col: Color = _payload.get("color", Color(1.0, 0.86, 0.35)) as Color
	var cat: String = str(_payload.get("category", "item"))

	var pk: PackedScene = _load_packed(mpath)
	if pk != null:
		var inst: Node3D = pk.instantiate() as Node3D
		inst.scale = Vector3(sc, sc, sc)
		if cat == "weapon":
			inst.rotation_degrees = Vector3(24.0, 0.0, 32.0)
			inst.position = Vector3(0.0, 0.28, 0.0)
		elif cat == "offhand":
			inst.rotation_degrees = Vector3(14.0, 0.0, 12.0)
			inst.position = Vector3(0.0, 0.24, 0.0)
		else:
			inst.position = Vector3(0.0, 0.08, 0.0)
		_mesh_pivot.add_child(inst)
	else:
		# Clean fallback crate mesh if a model ever fails to load
		var fallback := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.32, 0.32, 0.32)
		fallback.mesh = bx
		fallback.position = Vector3(0.0, 0.16, 0.0)
		_mesh_pivot.add_child(fallback)

	# Soft glowing ground ring beacon so dropped items are always easy to spot in grass!
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.44
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.78)
	rmat.emission_enabled = true
	rmat.emission = glow_col
	rmat.emission_energy_multiplier = 2.0
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = rmat
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.04, 0.0)
	add_child(ring)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.45, 0.0)
	_light.light_color = glow_col
	_light.light_energy = 1.25
	_light.omni_range = 4.6
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 24.0
	_light.distance_fade_length = 12.0
	add_child(_light)

	# Compact floating 3D name tag
	var cnt: int = int(_payload.get("count", 1))
	var nm: String = str(_payload.get("name", "Dropped Item"))
	_label = Label3D.new()
	_label.text = ("%s x%d" % [nm, cnt]) if cnt > 1 else nm
	_label.position = Vector3(0.0, 1.05, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.94, 0.74, 0.94)
	_label.outline_modulate = Color(0.06, 0.05, 0.08, 1.0)
	_label.outline_size = 7
	_label.font_size = 20
	_label.pixel_size = 0.0055
	if ResourceLoader.exists(ALAGARD_PATH):
		_label.font = load(ALAGARD_PATH) as Font
	add_child(_label)

	# Gentle forward toss arc
	var jitter: float = randf_range(-0.22, 0.22)
	var dir_j: Vector3 = flat_dir.rotated(Vector3.UP, jitter)
	_vel = dir_j * randf_range(2.2, 2.9) + Vector3(0.0, 3.1, 0.0)


func _sample_ground_y(wx: float, wz: float, fallback_y: float) -> float:
	var tree: SceneTree = get_tree()
	if tree != null:
		var world_node: Node = tree.get_first_node_in_group("open_world")
		if world_node != null and world_node.get("terrain") != null:
			var t_ref: Object = world_node.get("terrain")
			if t_ref != null and t_ref.has_method("get_height"):
				return float(t_ref.call("get_height", wx, wz)) + 0.05
	var w3d: World3D = get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(wx, fallback_y + 4.0, wz), Vector3(wx, fallback_y - 10.0, wz))
		q.collision_mask = 1
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return (hit.get("position", Vector3(wx, fallback_y, wz)) as Vector3).y + 0.05
	return maxf(0.05, fallback_y)


func _process(delta: float) -> void:
	_age += delta
	_remaining_time -= delta
	if _remaining_time <= 0.0:
		BillboardVFX.spawn(get_parent(), "dummy_stars", global_position + Vector3(0.0, 0.35, 0.0), 0.72)
		queue_free()
		return

	if not _settled:
		_vel.y -= 13.5 * delta
		global_position += _vel * delta
		var cur_ground: float = _sample_ground_y(global_position.x, global_position.z, _ground_y)
		if global_position.y <= cur_ground:
			global_position.y = cur_ground
			_vel = Vector3.ZERO
			_settled = true
	else:
		if _mesh_pivot != null:
			_mesh_pivot.rotation.y += delta * 1.45
			_mesh_pivot.position.y = sin(_age * 2.8) * 0.08 + 0.14
		# Subtle amber pulse warning during the final 30 seconds before 10-minute despawn!
		if _remaining_time < 30.0 and _label != null:
			var blink: float = 0.55 + 0.45 * sin(_age * 8.0)
			_label.modulate = Color(1.0, 0.56, 0.28, blink)


func can_interact() -> bool:
	return _settled and _remaining_time > 0.0


func get_interact_prompt() -> String:
	var nm: String = str(_payload.get("name", "Item"))
	var cnt: int = int(_payload.get("count", 1))
	var wt: float = float(_payload.get("weight", 0.5))
	var secs_total: int = maxi(0, int(ceil(_remaining_time)))
	var mins: int = secs_total / 60
	var secs: int = secs_total % 60
	var count_str: String = (" x%d" % cnt) if cnt > 1 else ""
	return "Pick up %s%s (%.1f kg  |  %d:%02d left)" % [nm, count_str, wt, mins, secs]


func interact(_player_node: Node) -> void:
	if not can_interact():
		return
	var gm: Node = get_node_or_null("/root/GameManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	if gm != null and gm.has_method("collect_dropped_item"):
		gm.call("collect_dropped_item", _payload)
	if am != null:
		am.call("play_sfx", "chest_open", -5.0)
	BillboardVFX.spawn(get_parent(), "heal_aura", global_position + Vector3(0.0, 0.4, 0.0), 0.72)
	queue_free()


static func _load_packed(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk
