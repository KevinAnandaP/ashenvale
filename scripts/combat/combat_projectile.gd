class_name CombatProjectile
extends Node3D
## High-speed continuous ray-swept 3D combat projectile supporting:
## - Physical arrows (arrow_A.gltf & arrow_B.gltf with subtle gravity arc)
## - Arcane Bolt (magic staff/wand light attack)
## - Ignis Fireball & Arcane Nova (AoE splash explosion + BillboardVFX + SFX)

const ARROW_A_PATH := "res://assets/models/weapons/arrow_A.gltf"
const ARROW_B_PATH := "res://assets/models/weapons/arrow_B.gltf"

static var _packed_cache: Dictionary = {}

var _kind: String = "arrow_a"
var _velocity := Vector3.ZERO
var _gravity: float = 0.0
var _damage: int = 20
var _damage_kind: String = "normal"
var _aoe_radius: float = 0.0
var _lifetime: float = 3.2
var _shooter: Node = null
var _from_enemy: bool = false
var _is_reflected: bool = false
var _hit_done: bool = false
var _stuck_timer: float = -1.0


static func launch(
	world_parent: Node,
	kind: String,
	start_pos: Vector3,
	direction: Vector3,
	damage: int,
	shooter: Node = null,
	from_enemy: bool = false,
	is_reflected: bool = false
) -> CombatProjectile:
	if world_parent == null:
		return null
	var proj := CombatProjectile.new()
	world_parent.add_child(proj)
	proj.global_position = start_pos
	proj._init_projectile(kind, direction.normalized(), damage, shooter, from_enemy, is_reflected)
	return proj


func _init_projectile(kind: String, dir: Vector3, damage: int, shooter: Node, from_enemy: bool = false, is_reflected: bool = false) -> void:
	_kind = kind
	_damage = damage
	_shooter = shooter
	_from_enemy = from_enemy
	_is_reflected = is_reflected

	match kind:
		"arrow_a":
			_velocity = dir * 38.0
			_gravity = 6.5
			_damage_kind = "normal"
			_aoe_radius = 0.0
			_build_arrow_visual(ARROW_A_PATH, false)
		"arrow_b":
			_velocity = dir * 44.0
			_gravity = 4.2
			_damage_kind = "fire"
			_aoe_radius = 2.0
			_build_arrow_visual(ARROW_B_PATH, true)
		"arcane_bolt":
			_velocity = dir * 30.0
			_gravity = 0.0
			_damage_kind = "arcane"
			_aoe_radius = 1.6
			_build_orb_visual(Color(0.84, 0.56, 1.0), Color(0.68, 0.36, 1.0), 0.16, 2.2)
		"nature_bolt":
			_velocity = dir * 31.0
			_gravity = 0.8
			_damage_kind = "nature"
			_aoe_radius = 2.0
			_build_orb_visual(Color(0.38, 0.98, 0.46), Color(0.24, 0.88, 0.34), 0.17, 2.4)
		"star_bolt":
			_velocity = dir * 38.0
			_gravity = 0.0
			_damage_kind = "starlight"
			_aoe_radius = 1.8
			_build_orb_visual(Color(0.76, 0.96, 1.0), Color(0.48, 0.86, 1.0), 0.15, 2.8)
		"star_meteor":
			_velocity = dir * 28.0
			_gravity = 4.0
			_damage_kind = "starlight"
			_aoe_radius = 4.0
			_build_orb_visual(Color(0.88, 0.96, 1.0), Color(0.55, 0.88, 1.0), 0.30, 3.8)
		"ember_bolt":
			_velocity = dir * 36.0
			_gravity = 0.6
			_damage_kind = "fire"
			_aoe_radius = 1.5
			_build_orb_visual(Color(1.0, 0.68, 0.22), Color(1.0, 0.46, 0.12), 0.13, 2.2)
		"magma_orb":
			_velocity = dir * 22.0
			_gravity = 9.5
			_damage_kind = "fire"
			_aoe_radius = 3.2
			_build_fireball_visual()
		"arcane_heavy":
			_velocity = dir * 24.0
			_gravity = 0.0
			_damage_kind = "arcane"
			_aoe_radius = 4.2
			_build_orb_visual(Color(0.92, 0.65, 1.0), Color(0.75, 0.38, 1.0), 0.28, 3.2)
		"fireball":
			_velocity = dir * 25.0
			_gravity = 1.2
			_damage_kind = "fire"
			_aoe_radius = 4.5
			_build_fireball_visual()
		_:
			_velocity = dir * 34.0
			_gravity = 5.0
			_build_arrow_visual(ARROW_A_PATH, false)

	if _is_reflected:
		_velocity *= 1.35
		_gravity *= 0.35
	_orient_along_velocity()


func _build_arrow_visual(model_path: String, glowing_tip: bool) -> void:
	var pk: PackedScene = _load_packed(model_path)
	if pk != null:
		var inst: Node3D = pk.instantiate() as Node3D
		# KayKit arrow tip points along +Z; rotate PI around Y so tip points along -Z (look_at forward)!
		inst.rotation.y = PI
		inst.scale = Vector3(0.82, 0.82, 0.82)
		add_child(inst)
	if glowing_tip:
		var tip := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.075
		sp.height = 0.15
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.82, 0.32)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.50, 0.12)
		mat.emission_energy_multiplier = 4.2
		sp.material = mat
		tip.mesh = sp
		tip.position = Vector3(0.0, 0.0, -0.42)
		add_child(tip)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.16)
		l.light_energy = 1.6
		l.omni_range = 5.0
		add_child(l)


func _build_orb_visual(core_col: Color, light_col: Color, radius: float, light_e: float) -> void:
	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = radius
	sp.height = radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = core_col
	mat.emission_enabled = true
	mat.emission = core_col
	mat.emission_energy_multiplier = 4.0
	sp.material = mat
	orb.mesh = sp
	add_child(orb)

	var l := OmniLight3D.new()
	l.light_color = light_col
	l.light_energy = light_e
	l.omni_range = 6.5
	add_child(l)


func _build_fireball_visual() -> void:
	_build_orb_visual(Color(1.0, 0.72, 0.22), Color(1.0, 0.48, 0.12), 0.24, 3.2)
	var vfx := BillboardVFX.new()
	add_child(vfx)
	vfx.setup("fire_flame", 1.15, 3.5)


func _orient_along_velocity() -> void:
	if _velocity.length_squared() > 0.01:
		var target: Vector3 = global_position + _velocity.normalized()
		var up_v: Vector3 = Vector3.UP if absf(_velocity.normalized().y) < 0.96 else Vector3.FORWARD
		look_at(target, up_v)


func _physics_process(delta: float) -> void:
	if _stuck_timer >= 0.0:
		_stuck_timer -= delta
		if _stuck_timer <= 0.0:
			queue_free()
		return

	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return

	var prev_pos: Vector3 = global_position
	_velocity.y -= _gravity * delta
	var next_pos: Vector3 = prev_pos + _velocity * delta

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(prev_pos, next_pos)
	# Player shots hit World (1) + Enemy (4); Enemy shots hit World (1) + Player (2)!
	query.collision_mask = (1 | 2) if _from_enemy else (1 | 4)
	if _shooter != null and not is_instance_valid(_shooter):
		_shooter = null
	if is_instance_valid(_shooter) and _shooter is CollisionObject3D:
		query.exclude = [(_shooter as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", next_pos) as Vector3
		var collider: Object = hit.get("collider", null)
		global_position = hit_pos
		_on_impact(hit_pos, collider)
		return

	global_position = next_pos
	_orient_along_velocity()


func _on_impact(hit_pos: Vector3, collider: Object) -> void:
	if _hit_done:
		return
	_hit_done = true
	var parent: Node = get_parent()
	var am: Node = get_node_or_null("/root/AudioManager")
	var dir_n: Vector3 = _velocity.normalized() if _velocity.length_squared() > 0.001 else Vector3.FORWARD

	# Direct target hit
	var valid_shooter: Node = _shooter if is_instance_valid(_shooter) else null
	var hit_target: Node = _find_damageable(collider)
	var already_damaged: Array[Node] = []
	var enemy_hit_kind: String = "projectile" if _damage_kind == "normal" else _damage_kind
	if hit_target != null and hit_target != valid_shooter:
		if _from_enemy:
			hit_target.call("take_damage", _damage, dir_n, enemy_hit_kind, valid_shooter)
		else:
			var out_kind: String = "reflected" if _is_reflected else _damage_kind
			hit_target.call("take_damage", _damage, dir_n, out_kind, _is_reflected or _damage_kind != "normal")
		already_damaged.append(hit_target)

	# AoE splash damage for Fireball, Heavy Arrow, and Arcane spells
	if _aoe_radius > 0.1:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var sh := SphereShape3D.new()
		sh.radius = _aoe_radius
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = sh
		params.transform = Transform3D(Basis.IDENTITY, hit_pos)
		params.collision_mask = 2 if _from_enemy else 4
		var hits: Array[Dictionary] = space.intersect_shape(params, 16)
		for res in hits:
			var tgt: Node = _find_damageable(res.get("collider", null))
			if tgt != null and tgt != valid_shooter and not already_damaged.has(tgt):
				already_damaged.append(tgt)
				var splash_dmg: int = maxi(1, int(round(float(_damage) * 0.80)))
				var push: Vector3 = (tgt.global_position - hit_pos).normalized() if tgt is Node3D else dir_n
				if _from_enemy:
					tgt.call("take_damage", splash_dmg, push, enemy_hit_kind, valid_shooter)
				else:
					tgt.call("take_damage", splash_dmg, push, _damage_kind, false)

	# Impact VFX & SFX
	match _kind:
		"fireball":
			BillboardVFX.spawn(parent, "explosion_big", hit_pos + Vector3(0.0, 0.35, 0.0), 1.2)
			BillboardVFX.spawn(parent, "fire_burst", hit_pos + Vector3(0.0, 0.35, 0.0), 1.35)
			if am != null:
				am.call("play_sfx", "fire_hit", -3.0)
			queue_free()
		"arcane_heavy":
			BillboardVFX.spawn(parent, "arcane_burst", hit_pos + Vector3(0.0, 0.25, 0.0), 1.55)
			if am != null:
				am.call("play_sfx", "spell_cast", -3.5)
			queue_free()
		"arcane_bolt":
			BillboardVFX.spawn(parent, "arcane_burst", hit_pos, 0.85)
			if am != null:
				am.call("play_sfx", "hit_impact", -6.0)
			queue_free()
		"nature_bolt":
			BillboardVFX.spawn(parent, "nature_burst", hit_pos + Vector3(0.0, 0.2, 0.0), 1.05)
			if am != null:
				am.call("play_sfx", "spell_cast", -6.0)
			queue_free()
		"star_bolt":
			BillboardVFX.spawn(parent, "star_constellation", hit_pos + Vector3(0.0, 0.15, 0.0), 0.92)
			if am != null:
				am.call("play_sfx", "electric_hit", -7.5)
			queue_free()
		"star_meteor":
			BillboardVFX.spawn(parent, "star_constellation", hit_pos + Vector3(0.0, 0.45, 0.0), 1.55)
			BillboardVFX.spawn(parent, "lightning_strike", hit_pos + Vector3(0.0, 1.4, 0.0), 1.05)
			if am != null:
				am.call("play_sfx", "electric_hit", -3.0)
				am.call("play_ground_slam", "hammer")
			queue_free()
		"ember_bolt":
			BillboardVFX.spawn(parent, "fire_burst", hit_pos, 0.72)
			if am != null:
				am.call("play_sfx", "fire_hit", -6.5)
			queue_free()
		"magma_orb":
			BillboardVFX.spawn(parent, "magma_eruption", hit_pos + Vector3(0.0, 0.45, 0.0), 1.35)
			BillboardVFX.spawn(parent, "fire_burst", hit_pos + Vector3(0.0, 0.25, 0.0), 1.05)
			if am != null:
				am.call("play_sfx", "fire_hit", -3.5)
			queue_free()
		"arrow_b":
			BillboardVFX.spawn(parent, "fire_burst", hit_pos, 0.85)
			if am != null:
				am.call("play_sfx", "fire_hit", -5.5)
			queue_free()
		_:
			BillboardVFX.spawn(parent, "slash_hit", hit_pos, 0.72)
			if am != null:
				am.call("play_sfx", "hit_impact", -6.0)
			# Stick regular arrows into wood/ground/dummy briefly for super tactile feel!
			if hit_target == null:
				_stuck_timer = 3.5
			else:
				queue_free()


func _find_damageable(obj: Object) -> Node:
	if not is_instance_valid(obj) or not (obj is Node):
		return null
	var cur: Node = obj as Node
	while cur != null:
		if cur.has_method("take_damage"):
			return cur
		cur = cur.get_parent()
	return null


static func _load_packed(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk
