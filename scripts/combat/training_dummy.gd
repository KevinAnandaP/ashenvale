class_name TrainingDummy
extends StaticBody3D
## Reactive Outpost Combat Training Dummy (Layer 1 solid + Layer 3 Enemy hitbox).
## Responds to every melee combo, heavy attack, arrow, fireball, and lightning bolt with
## spring-damped knockback wobble, hit-flash, floating Alagard DamageNumbers, and live combo DPS readout!

const DUMMY_MODEL_PATH := "res://assets/models/props/Dummy.gltf"
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

@export var max_hp: int = 250

var _hp: int = 250
var _combo_dmg: int = 0
var _combo_reset_timer: float = 0.0
var _first_break_awarded: bool = false

var _pivot: Node3D = null
var _label: Label3D = null
var _meshes: Array[MeshInstance3D] = []
var _flash_timer: float = 0.0

var _tilt_x: float = 0.0
var _tilt_z: float = 0.0
var _vel_x: float = 0.0
var _vel_z: float = 0.0


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = 1 | 4 # World + Enemy hitbox layer
	collision_mask = 0
	_hp = max_hp

	_pivot = Node3D.new()
	_pivot.name = "DummyPivot"
	add_child(_pivot)

	if ResourceLoader.exists(DUMMY_MODEL_PATH):
		var pk: PackedScene = load(DUMMY_MODEL_PATH) as PackedScene
		if pk != null:
			var inst: Node3D = pk.instantiate() as Node3D
			inst.scale = Vector3(1.18, 1.18, 1.18)
			_pivot.add_child(inst)
			_collect_meshes(inst)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.48
	cap.height = 1.95
	col.shape = cap
	col.position = Vector3(0.0, 0.98, 0.0)
	add_child(col)

	_label = Label3D.new()
	_label.text = "Training Dummy\nHP: %d / %d" % [_hp, max_hp]
	_label.position = Vector3(0.0, 2.38, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.shaded = false
	_label.font_size = 28
	_label.pixel_size = 0.0068
	_label.outline_size = 7
	_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
	_label.modulate = Color(0.98, 0.92, 0.72)
	if ResourceLoader.exists(ALAGARD_PATH):
		_label.font = load(ALAGARD_PATH) as Font
	add_child(_label)


func take_damage(amount: int, hit_dir: Vector3 = Vector3.FORWARD, dmg_kind: String = "normal", is_heavy: bool = false) -> void:
	var dmg: int = maxi(1, amount)
	_hp -= dmg
	_combo_dmg += dmg
	_combo_reset_timer = 3.2

	# Spawn floating Alagard damage number right above the dummy!
	var suffix: String = "!" if (dmg_kind == "crit" or is_heavy) else ""
	DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.85, 0.0), "%d%s" % [dmg, suffix], dmg_kind)

	# Spring-damped knockback wobble away from incoming hit direction!
	var local_dir: Vector3 = (global_transform.basis.inverse() * hit_dir).normalized()
	var kick: float = 9.5 if is_heavy else 5.8
	_vel_x += local_dir.z * kick
	_vel_z -= local_dir.x * kick

	# Brief crisp hit-flash
	_flash_timer = 0.09
	_set_hit_flash(true)

	if _hp <= 0:
		BillboardVFX.spawn(get_parent(), "dummy_stars", global_position + Vector3(0.0, 1.45, 0.0), 1.35)
		DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.25, 0.0), "COMBO %d!" % _combo_dmg, "crit")
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "enemy_death", -5.0)
		if not _first_break_awarded:
			_first_break_awarded = true
			var gm: Node = get_node_or_null("/root/GameManager")
			if gm != null:
				gm.call("add_xp", 25)
				gm.call("notify", "Combat Practice Complete! (+25 XP)")
		_hp = max_hp

	_refresh_label()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_hit_flash(false)

	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_dmg = 0
			_hp = max_hp
			_refresh_label()

	# Damped harmonic spring wobble
	var stiffness: float = 55.0
	var damping: float = 6.5
	_vel_x += (-stiffness * _tilt_x - damping * _vel_x) * delta
	_vel_z += (-stiffness * _tilt_z - damping * _vel_z) * delta
	_tilt_x = clampf(_tilt_x + _vel_x * delta, -0.55, 0.55)
	_tilt_z = clampf(_tilt_z + _vel_z * delta, -0.55, 0.55)
	if _pivot != null:
		_pivot.rotation.x = _tilt_x
		_pivot.rotation.z = _tilt_z


func _refresh_label() -> void:
	if _label == null:
		return
	if _combo_dmg > 0:
		_label.text = "Training Dummy\nHP: %d / %d  |  Combo: %d" % [_hp, max_hp, _combo_dmg]
	else:
		_label.text = "Training Dummy\nHP: %d / %d" % [_hp, max_hp]


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child)


func _set_hit_flash(on: bool) -> void:
	for mi in _meshes:
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				if not sm.has_meta("dummy_unique"):
					sm = sm.duplicate() as StandardMaterial3D
					sm.set_meta("dummy_unique", true)
					mi.set_surface_override_material(surf, sm)
				sm.emission_enabled = on
				if on:
					sm.emission = Color(1.0, 0.92, 0.72)
					sm.emission_energy_multiplier = 1.15
