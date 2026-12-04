class_name LootDrop
extends Node3D
## Physical 3D spinning enemy loot pickup (Coin Piles, Health Potions, Mana Flasks, Boss Chalices)
## with playful drop pop, gentle bobbing, magnetic pull into hero, SFX, and floating popups.

const DROP_MODELS: Dictionary = {
	"gold": {"path": "res://assets/models/props/Coin_Pile.gltf", "scale": 1.35, "color": Color(1.0, 0.86, 0.25)},
	"boss_chalice": {"path": "res://assets/models/props/Chalice.gltf", "scale": 1.65, "color": Color(1.0, 0.90, 0.32)},
	"health_potion": {"path": "res://assets/models/props/Potion_1.gltf", "scale": 1.35, "color": Color(1.0, 0.28, 0.34)},
	"mana_orb": {"path": "res://assets/models/props/Potion_4.gltf", "scale": 1.35, "color": Color(0.36, 0.74, 1.0)},
}

static var _packed_cache: Dictionary = {}

var _kind: String = "gold"
var _amount: int = 10
var _vel := Vector3.ZERO
var _ground_y: float = 0.0
var _settled: bool = false
var _age: float = 0.0
var _mesh_pivot: Node3D = null


static func spawn(world_parent: Node, world_pos: Vector3, kind: String, amount: int) -> LootDrop:
	if world_parent == null:
		return null
	var drop := LootDrop.new()
	world_parent.add_child(drop)
	drop.global_position = world_pos
	drop._init_drop(kind, amount)
	return drop


func _init_drop(kind: String, amount: int) -> void:
	_kind = kind if DROP_MODELS.has(kind) else "gold"
	_amount = maxi(1, amount)
	_ground_y = global_position.y - 0.35

	var world_node: Node = get_tree().get_first_node_in_group("open_world")
	if world_node != null and world_node.get("terrain") != null:
		var t_ref: Object = world_node.get("terrain")
		if t_ref != null and t_ref.has_method("get_height"):
			_ground_y = float(t_ref.call("get_height", global_position.x, global_position.z)) + 0.12

	var cfg: Dictionary = DROP_MODELS[_kind] as Dictionary
	var mpath: String = str(cfg.get("path", ""))
	var sc: float = float(cfg.get("scale", 1.2))
	var glow_col: Color = cfg.get("color", Color(1.0, 0.85, 0.3)) as Color

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var pk: PackedScene = _load_packed(mpath)
	if pk != null:
		var inst: Node3D = pk.instantiate() as Node3D
		inst.scale = Vector3(sc, sc, sc)
		_mesh_pivot.add_child(inst)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 0.35, 0.0)
	light.light_color = glow_col
	light.light_energy = 1.6 if _kind == "boss_chalice" else 1.0
	light.omni_range = 4.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 22.0
	light.distance_fade_length = 12.0
	add_child(light)

	# Playful pop outward on spawn!
	var ang: float = randf() * TAU
	var spd: float = randf_range(1.6, 3.2)
	_vel = Vector3(cos(ang) * spd, randf_range(3.6, 5.0), sin(ang) * spd)


func _process(delta: float) -> void:
	_age += delta
	if _age >= 45.0:
		queue_free()
		return

	if _mesh_pivot != null:
		_mesh_pivot.rotation.y += delta * 2.4
		if _settled:
			_mesh_pivot.position.y = sin(_age * 3.6) * 0.11 + 0.16

	if not _settled:
		_vel.y -= 13.5 * delta
		global_position += _vel * delta
		if global_position.y <= _ground_y:
			global_position.y = _ground_y
			_vel = Vector3.ZERO
			_settled = true
		return

	# Magnetic pickup into the Hero after 0.35s settle grace!
	if _age < 0.35:
		return
	var player: Node = get_tree().get_first_node_in_group("player")
	if not (player is Node3D) or not is_instance_valid(player):
		return
	var p3: Node3D = player as Node3D
	var target_pos: Vector3 = p3.global_position + Vector3(0.0, 0.95, 0.0)
	var dist: float = global_position.distance_to(target_pos)
	if dist < 3.4:
		var pull_spd: float = lerpf(15.0, 5.5, clampf(dist / 3.4, 0.0, 1.0))
		global_position = global_position.move_toward(target_pos, pull_spd * delta)
		if dist < 0.85:
			_collect(p3)


func _collect(player: Node3D) -> void:
	var gm: Node = get_node_or_null("/root/GameManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	var parent: Node = get_parent()
	var pop_pos: Vector3 = player.global_position + Vector3(0.0, 1.9, 0.0)

	if _kind == "gold" or _kind == "boss_chalice":
		if gm != null:
			gm.call("add_gold", _amount)
		if am != null:
			am.call("play_sfx", "coin", -4.0)
		DamageNumber.spawn(parent, pop_pos, "+%dg" % _amount, "parry")
	elif _kind == "health_potion":
		if gm != null:
			gm.call("add_potion", _amount)
		if am != null:
			am.call("play_sfx", "heal", -5.0)
		DamageNumber.spawn(parent, pop_pos, "+%d Potion" % _amount, "heal")
	elif _kind == "mana_orb":
		if gm != null:
			var cur_m: float = float(gm.get("mana"))
			var max_m: float = float(gm.get("max_mana"))
			gm.set("mana", minf(max_m, cur_m + float(_amount)))
			gm.emit_signal("stats_changed")
		if am != null:
			am.call("play_sfx", "buff_aura", -6.0)
		DamageNumber.spawn(parent, pop_pos, "+%d MP" % _amount, "mana")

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
