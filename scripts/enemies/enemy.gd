extends CharacterBody3D
class_name EnemyController
## ARPG Enemy supporting Imp, Puglin, and Elite/Boss variants using Bestiary GLBs
## + Universal Animation Library clips.

enum EnemyKind { IMP, PUGLIN }

@export var enemy_kind: EnemyKind = EnemyKind.PUGLIN
@export var display_name: String = "Puglin"
@export_range(1, 3) var color_variant: int = 1
@export var is_boss: bool = false
@export var max_hp: int = 75
@export var move_speed: float = 3.8
@export var aggro_range: float = 12.0
@export var attack_range: float = 2.0
@export var attack_damage: int = 12
@export var xp_reward: int = 35
@export var gold_reward: int = 18
@export var respawn_delay: float = 28.0

@onready var model_pivot: Node3D = $ModelPivot
@onready var hp_label: Label3D = $HpLabel

var _hp: int = 75
var _home_pos: Vector3 = Vector3.ZERO
var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _attack_cooldown: float = 0.0
var _attack_timer: float = 0.0
var _attack_hit_done: bool = false
var _hurt_timer: float = 0.0
var _is_dead: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) * 1.9


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	_home_pos = global_position
	_hp = max_hp
	if is_boss:
		scale = Vector3(1.55, 1.55, 1.55)
		attack_range *= 1.35
	_load_model()
	_update_hp_label()


func _load_model() -> void:
	var model_path := "res://assets/models/enemies/Imp.glb" if enemy_kind == EnemyKind.IMP else "res://assets/models/enemies/Puglin.glb"
	if not ResourceLoader.exists(model_path):
		push_error("EnemyController: Missing model " + model_path)
		return
	var packed := load(model_path) as PackedScene
	_model_root = packed.instantiate() as Node3D
	model_pivot.add_child(_model_root)
	_model_root.rotation.y = PI

	# Apply color variant texture if variant 2 or 3
	var prefix := "T_Imp_BaseColor_" if enemy_kind == EnemyKind.IMP else "T_Puglin_BaseColor_"
	var tex_path := "res://assets/models/enemies/%s%d.png" % [prefix, color_variant]
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		_apply_albedo_override(_model_root, tex)

	_anim_player = AnimationHub.setup_animation_player(_model_root)
	_play_anim("Zombie_Idle_Loop", 0.1)


func _apply_albedo_override(node: Node, tex: Texture2D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surf_idx in mi.get_surface_override_material_count():
			var mat := mi.get_active_material(surf_idx)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				dup.albedo_texture = tex
				if is_boss:
					dup.emission_enabled = true
					dup.emission = Color(0.8, 0.25, 0.1)
					dup.emission_energy_multiplier = 0.45
				mi.set_surface_override_material(surf_idx, dup)
	for child in node.get_children():
		_apply_albedo_override(child, tex)


func _physics_process(delta: float) -> void:
	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		velocity.y -= _gravity * delta
		move_and_slide()
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta

	if _hurt_timer > 0.0:
		_hurt_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		velocity.y -= _gravity * delta
		move_and_slide()
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return

	var to_player := player.global_position - global_position
	var flat_to_player := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat_to_player.length()

	if _attack_timer > 0.0:
		_attack_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		if not _attack_hit_done and _attack_timer <= 0.35:
			_attack_hit_done = true
			if dist <= attack_range + 0.7 and player.has_method("take_damage"):
				var knock := flat_to_player.normalized() * 6.5
				player.take_damage(attack_damage, knock)
	elif dist <= attack_range and _attack_cooldown <= 0.0:
		_start_attack(flat_to_player)
	elif dist <= aggro_range and global_position.distance_to(_home_pos) <= aggro_range * 1.9:
		var dir := flat_to_player.normalized()
		velocity.x = move_toward(velocity.x, dir.x * move_speed, 18.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * move_speed, 18.0 * delta)
		model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, atan2(-dir.x, -dir.z), 9.0 * delta)
		_play_anim("Jog_Fwd_Loop" if enemy_kind == EnemyKind.IMP else "Zombie_Walk_Fwd_Loop", 0.14)
	else:
		# Return to home spot
		var to_home := _home_pos - global_position
		var flat_home := Vector3(to_home.x, 0.0, to_home.z)
		if flat_home.length() > 0.8:
			var hdir := flat_home.normalized()
			velocity.x = move_toward(velocity.x, hdir.x * (move_speed * 0.7), 12.0 * delta)
			velocity.z = move_toward(velocity.z, hdir.z * (move_speed * 0.7), 12.0 * delta)
			model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, atan2(-hdir.x, -hdir.z), 6.0 * delta)
			_play_anim("Zombie_Walk_Fwd_Loop", 0.16)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			_play_anim("Zombie_Idle_Loop", 0.18)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()


func _start_attack(flat_dir: Vector3) -> void:
	if flat_dir.length() > 0.05:
		model_pivot.rotation.y = atan2(-flat_dir.x, -flat_dir.z)
	_attack_timer = 0.72
	_attack_cooldown = 1.45 if enemy_kind == EnemyKind.IMP else 1.75
	_attack_hit_done = false
	var anim := "Punch_Jab" if enemy_kind == EnemyKind.IMP else "Zombie_Scratch"
	_play_anim(anim, 0.06, 1.15)


func take_damage(amount: int, knockback: Vector3 = Vector3.ZERO, is_crit: bool = false) -> void:
	if _is_dead:
		return
	_hp = maxi(0, _hp - amount)
	_hurt_timer = 0.24
	_attack_timer = 0.0
	velocity.x = knockback.x
	velocity.z = knockback.z
	_update_hp_label()

	var col := Color(1.0, 0.85, 0.2) if is_crit else Color.WHITE
	DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 2.0, 0), str(amount), col, is_crit)

	if _hp <= 0:
		_die()
	else:
		_play_anim("Hit_Chest", 0.05, 1.25)


func _die() -> void:
	_is_dead = true
	hp_label.visible = false
	collision_layer = 0
	GameState.enemies_defeated += 1
	GameState.add_xp(xp_reward)
	AudioManager.play_sfx("enemy_death")
	_play_anim("Death01", 0.08)
	VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), "Effect_PuffAndStars_1_120x109.png", 120, 109, 1.4, Color(1.0, 0.75, 0.4))

	# Spawn coin pickup (and potion chance)
	var pickup_script := load("res://scripts/world/pickup.gd")
	if pickup_script != null:
		var coin := Area3D.new()
		coin.set_script(pickup_script)
		coin.set("pickup_type", "gold")
		coin.set("amount", gold_reward)
		get_tree().current_scene.add_child(coin)
		coin.global_position = global_position + Vector3(0, 0.5, 0)

		if is_boss or randf() < 0.32:
			var pot := Area3D.new()
			pot.set_script(pickup_script)
			pot.set("pickup_type", "potion")
			pot.set("amount", 1)
			get_tree().current_scene.add_child(pot)
			pot.global_position = global_position + Vector3(0.7, 0.5, 0.4)

	await get_tree().create_timer(2.2).timeout
	visible = false
	await get_tree().create_timer(respawn_delay).timeout
	_respawn()


func _respawn() -> void:
	global_position = _home_pos
	velocity = Vector3.ZERO
	_hp = max_hp
	_is_dead = false
	collision_layer = 4
	visible = true
	hp_label.visible = true
	_update_hp_label()
	_play_anim("Zombie_Idle_Loop", 0.1)


func _update_hp_label() -> void:
	var tag := "[BOSS] " if is_boss else ""
	hp_label.text = "%s%s  %d/%d" % [tag, display_name, _hp, max_hp]
	hp_label.modulate = Color(1.0, 0.55, 0.25) if is_boss else Color(1.0, 0.9, 0.9)


func _play_anim(anim_name: String, blend: float = 0.12, speed: float = 1.0) -> void:
	if _anim_player == null:
		return
	var full := "ual/" + anim_name
	if not _anim_player.has_animation(full):
		return
	if _current_anim == full and _anim_player.is_playing():
		return
	_current_anim = full
	_anim_player.play(full, blend, speed)
