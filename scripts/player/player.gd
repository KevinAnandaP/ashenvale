extends CharacterBody3D
class_name PlayerController
## Third-person 3D ARPG Player Controller with 3-hit melee combo, heavy cleave,
## arcane nova skill, dodge-roll with i-frames, dynamic KayKit weapon attachment,
## and smooth orbit SpringArm camera.

@export var walk_speed: float = 5.5
@export var sprint_speed: float = 8.6
@export var jump_velocity: float = 6.2
@export var dodge_speed: float = 12.0
@export var mouse_sensitivity: float = 0.0028
@export var turn_speed: float = 11.0
@export var default_outfit_path: String = "res://assets/models/characters/outfits/Male_Ranger.gltf"

@onready var model_pivot: Node3D = $ModelPivot
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var interact_area: Area3D = $InteractArea

var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _weapon_anchor: BoneAttachment3D = null
var _weapon_instance: Node3D = null
var _current_anim: String = ""

var _yaw: float = 0.0
var _pitch: float = -0.28
var _camera_shake: float = 0.0

var _is_attacking: bool = false
var _is_dodging: bool = false
var _is_invulnerable: bool = false
var _is_dead: bool = false
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _attack_timer: float = 0.0
var _attack_hit_done: bool = false
var _attack_hit_time: float = 0.2
var _attack_damage_mult: float = 1.0
var _attack_range_bonus: float = 0.0
var _attack_is_aoe: bool = false
var _dodge_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3.FORWARD
var _lunge_velocity: Vector3 = Vector3.ZERO
var _spawn_position: Vector3 = Vector3.ZERO

var _nearby_interactable: Node = null
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 1.9


func _ready() -> void:
	add_to_group("player")
	_spawn_position = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_load_character_model(default_outfit_path)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.player_died.connect(_on_player_died)
	GameState.level_up.connect(_on_level_up)
	_equip_weapon_model(GameState.get_equipped_weapon())


func _load_character_model(model_path: String) -> void:
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
		_weapon_anchor = null
		_weapon_instance = null

	if not ResourceLoader.exists(model_path):
		push_error("PlayerController: Missing character model " + model_path)
		return

	var packed := load(model_path) as PackedScene
	_model_root = packed.instantiate() as Node3D
	model_pivot.add_child(_model_root)
	# Quaternius models face +Z; rotate so forward matches -Z.
	_model_root.rotation.y = PI

	_anim_player = AnimationHub.setup_animation_player(_model_root)

	var skel := AnimationHub.find_skeleton(_model_root)
	if skel != null:
		_weapon_anchor = BoneAttachment3D.new()
		_weapon_anchor.name = "RightHandAnchor"
		_weapon_anchor.bone_name = "hand_r"
		skel.add_child(_weapon_anchor)

	_play_anim("Sword_Idle", 0.1)


func swap_outfit(to_ranger: bool) -> void:
	GameState.is_ranger_outfit = to_ranger
	var path := "res://assets/models/characters/outfits/Male_Ranger.gltf" if to_ranger else "res://assets/models/characters/outfits/Male_Peasant.gltf"
	_load_character_model(path)
	_equip_weapon_model(GameState.get_equipped_weapon())
	VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.1, 0), "Effect_PuffAndStars_1_120x109.png", 120, 109, 1.3, Color(1.0, 0.95, 0.7))


func _equip_weapon_model(weapon_data: Dictionary) -> void:
	if _weapon_anchor == null:
		return
	if _weapon_instance != null:
		_weapon_instance.queue_free()
		_weapon_instance = null

	var path: String = str(weapon_data.get("model", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	_weapon_instance = packed.instantiate() as Node3D
	_weapon_anchor.add_child(_weapon_instance)
	_weapon_instance.position = Vector3(0.0, 0.08, 0.02)
	_weapon_instance.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_weapon_instance.scale = weapon_data.get("scale", Vector3.ONE) as Vector3


func _on_weapon_changed(weapon_data: Dictionary) -> void:
	_equip_weapon_model(weapon_data)


func _on_level_up(_new_level: int) -> void:
	VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.2, 0), "Effect_Constellation_1_299x313.png", 299, 313, 1.7, Color(1.0, 0.88, 0.4))
	DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 2.3, 0), "LEVEL UP!", Color(1.0, 0.85, 0.2), true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -1.05, 0.45)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	_update_camera(delta)
	_update_interactable()

	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		velocity.y -= _gravity * delta
		move_and_slide()
		return

	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	# Input actions
	if Input.is_action_just_pressed("swap_weapon"):
		GameState.cycle_weapon()
	if Input.is_action_just_pressed("use_potion") and not _is_attacking and not _is_dodging:
		if GameState.try_use_potion():
			_play_anim("Consume", 0.08)
			VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.1, 0), "Effect_PuffAndStars_1_120x109.png", 120, 109, 1.2, Color(0.35, 1.0, 0.55))
			DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 2.0, 0), "+%d HP" % int(GameState.max_hp * 0.5), Color(0.35, 1.0, 0.5))
	if Input.is_action_just_pressed("interact") and _nearby_interactable != null:
		if _nearby_interactable.has_method("interact"):
			_nearby_interactable.interact(self)

	# Dodge Roll
	if Input.is_action_just_pressed("dodge") and not _is_dodging and is_on_floor():
		if GameState.spend_stamina(22.0):
			_start_dodge()

	# Attacks & Skills
	if not _is_dodging and not _is_attacking and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_action_just_pressed("attack_light"):
			_start_light_attack()
		elif Input.is_action_just_pressed("attack_heavy"):
			if GameState.spend_stamina(20.0):
				_start_heavy_attack()
		elif Input.is_action_just_pressed("skill_cast"):
			if GameState.spend_mana(24.0):
				_start_arcane_skill()

	# Active state updates
	var sprinting := false
	if _is_dodging:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * dodge_speed
		velocity.z = _dodge_dir.z * dodge_speed
		if _dodge_timer <= 0.0:
			_is_dodging = false
			_is_invulnerable = false
	elif _is_attacking:
		_attack_timer -= delta
		if not _attack_hit_done and _attack_timer <= _attack_hit_time:
			_attack_hit_done = true
			_execute_attack_hit()
		velocity.x = _lunge_velocity.x
		velocity.z = _lunge_velocity.z
		_lunge_velocity = _lunge_velocity.move_toward(Vector3.ZERO, 22.0 * delta)
		if _attack_timer <= 0.0:
			_is_attacking = false
	else:
		var move_dir := _get_move_direction()
		sprinting = Input.is_action_pressed("sprint") and move_dir.length() > 0.1 and GameState.stamina > 2.0
		if sprinting:
			GameState.spend_stamina(16.0 * delta)
		var speed := sprint_speed if sprinting else walk_speed
		if move_dir.length() > 0.05:
			velocity.x = move_toward(velocity.x, move_dir.x * speed, 36.0 * delta)
			velocity.z = move_toward(velocity.z, move_dir.z * speed, 36.0 * delta)
			var target_yaw := atan2(-move_dir.x, -move_dir.z)
			model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, target_yaw, turn_speed * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 32.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 32.0 * delta)

		if is_on_floor() and Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
			_play_anim("Jump_Start", 0.06)
			AudioManager.play_sfx("jump", -8.0)

		_update_locomotion_anim(move_dir.length(), sprinting)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()
	GameState.regen_resources(delta, not sprinting and not _is_dodging and not _is_attacking)


func _get_move_direction() -> Vector3:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input_vec.length() < 0.05:
		return Vector3.ZERO
	var cam_basis := Basis(Vector3.UP, _yaw)
	var dir := (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	return dir


func _start_dodge() -> void:
	_is_dodging = true
	_is_attacking = false
	_is_invulnerable = true
	_dodge_timer = 0.42
	var dir := _get_move_direction()
	if dir.length() < 0.1:
		dir = -model_pivot.global_transform.basis.z
	_dodge_dir = dir.normalized()
	model_pivot.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	_play_anim("Roll", 0.05, 1.35)
	AudioManager.play_sfx("dodge")


func _start_light_attack() -> void:
	_is_attacking = true
	_attack_hit_done = false
	_attack_is_aoe = false
	_combo_step = (_combo_step % 3) + 1
	_combo_reset_timer = 1.25

	var face_dir := _get_move_direction()
	if face_dir.length() > 0.1:
		model_pivot.rotation.y = atan2(-face_dir.x, -face_dir.z)
	var fwd := -model_pivot.global_transform.basis.z
	_lunge_velocity = fwd * 4.5

	match _combo_step:
		1:
			_attack_timer = 0.42
			_attack_hit_time = 0.22
			_attack_damage_mult = 1.0
			_attack_range_bonus = 0.0
			_play_anim("Sword_Regular_A", 0.06, 1.25)
		2:
			_attack_timer = 0.42
			_attack_hit_time = 0.22
			_attack_damage_mult = 1.15
			_attack_range_bonus = 0.15
			_play_anim("Sword_Regular_B", 0.06, 1.25)
		_:
			_attack_timer = 0.52
			_attack_hit_time = 0.24
			_attack_damage_mult = 1.45
			_attack_range_bonus = 0.35
			_play_anim("Sword_Regular_C", 0.06, 1.2)
	AudioManager.play_sfx("sword_swing")


func _start_heavy_attack() -> void:
	_is_attacking = true
	_attack_hit_done = false
	_attack_is_aoe = false
	_combo_step = 0
	var fwd := -model_pivot.global_transform.basis.z
	_lunge_velocity = fwd * 6.0
	_attack_timer = 0.65
	_attack_hit_time = 0.30
	_attack_damage_mult = 1.85
	_attack_range_bonus = 0.6
	_play_anim("Sword_Heavy_Combo", 0.06, 1.35)
	AudioManager.play_sfx("heavy_swing", -3.0, 0.06)


func _start_arcane_skill() -> void:
	_is_attacking = true
	_attack_hit_done = false
	_attack_is_aoe = true
	_lunge_velocity = Vector3.ZERO
	_attack_timer = 0.62
	_attack_hit_time = 0.32
	_attack_damage_mult = 2.1
	_attack_range_bonus = 2.4
	_play_anim("Spell_Simple_Shoot", 0.06, 1.2)
	AudioManager.play_sfx("spell_cast")


func _execute_attack_hit() -> void:
	var weapon := GameState.get_equipped_weapon()
	var hit_range: float = float(weapon["range"]) + _attack_range_bonus
	var fwd := -model_pivot.global_transform.basis.z
	var center := global_position + Vector3(0.0, 1.0, 0.0) + (Vector3.ZERO if _attack_is_aoe else fwd * (hit_range * 0.55))

	if _attack_is_aoe:
		VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.2, 0), "Effect_Explosion_1_517x517.png", 517, 517, 2.2, Color(0.55, 0.85, 1.0))
		add_camera_shake(0.28)
	else:
		var vfx_file := "Effect_BigHit_1_557x553.png" if _attack_damage_mult >= 1.4 else "Effect_SmallHit_1_532x528.png"
		var fw := 557 if _attack_damage_mult >= 1.4 else 532
		var fh := 553 if _attack_damage_mult >= 1.4 else 528
		VfxBillboard.spawn_vfx_free(get_tree().current_scene, center, vfx_file, fw, fh, 0.85 if _attack_damage_mult < 1.4 else 1.25, Color(1.0, 0.92, 0.7))

	var dmg := GameState.get_attack_damage(_attack_damage_mult)
	var is_crit := _attack_damage_mult >= 1.45
	var hit_any := false

	for target in get_tree().get_nodes_in_group("damageable"):
		if not (target is Node3D) or target == self:
			continue
		var target_3d: Node3D = target as Node3D
		var dist: float = center.distance_to(target_3d.global_position + Vector3(0.0, 1.0, 0.0))
		var radius: float = hit_range if _attack_is_aoe else (hit_range * 0.75)
		if dist <= radius and target_3d.has_method("take_damage"):
			var knock: Vector3 = (target_3d.global_position - global_position).normalized() * (8.5 if is_crit else 4.5)
			target_3d.call("take_damage", dmg, knock, is_crit)
			hit_any = true

	if hit_any:
		AudioManager.play_sfx("crit_impact" if is_crit else "hit_impact")
		add_camera_shake(0.18 if is_crit else 0.08)


func take_damage(amount: int, knockback: Vector3 = Vector3.ZERO) -> void:
	if _is_invulnerable or _is_dead:
		return
	GameState.damage_player(float(amount))
	AudioManager.play_sfx("player_hurt")
	add_camera_shake(0.22)
	velocity.x += knockback.x
	velocity.z += knockback.z
	VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.1, 0), "Effect_BloodImpact_1_69x60.png", 69, 60, 0.9, Color(1.0, 0.35, 0.35))
	DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 2.0, 0), "-%d" % amount, Color(1.0, 0.3, 0.3))
	if not _is_dead and not _is_attacking:
		_play_anim("Hit_Chest", 0.05)


func _on_player_died() -> void:
	_is_dead = true
	_is_attacking = false
	_is_dodging = false
	_play_anim("Death01", 0.1)
	GameState.notify("You fell in battle... Returning to village...")
	await get_tree().create_timer(2.4).timeout
	global_position = _spawn_position
	velocity = Vector3.ZERO
	_is_dead = false
	GameState.respawn_player()
	_play_anim("Sword_Idle", 0.15)


func _update_locomotion_anim(move_len: float, sprinting: bool) -> void:
	if not is_on_floor():
		_play_anim("Jump_Loop", 0.12)
	elif move_len > 0.1:
		_play_anim("Sprint_Loop" if sprinting else "Jog_Fwd_Loop", 0.12)
	else:
		_play_anim("Sword_Idle", 0.15)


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


func _update_camera(delta: float) -> void:
	camera_pivot.rotation.y = _yaw
	camera_pivot.rotation.x = _pitch
	if _camera_shake > 0.0:
		_camera_shake = maxf(0.0, _camera_shake - delta * 1.8)
		camera.h_offset = randf_range(-_camera_shake, _camera_shake) * 0.45
		camera.v_offset = randf_range(-_camera_shake, _camera_shake) * 0.45
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func add_camera_shake(amount: float) -> void:
	_camera_shake = minf(0.45, _camera_shake + amount)


func _update_interactable() -> void:
	var best: Node = null
	var best_dist: float = 999.0
	for area in interact_area.get_overlapping_areas():
		var owner_node: Node = area.get_parent()
		if owner_node is Node3D and owner_node.has_method("get_prompt"):
			var owner_3d: Node3D = owner_node as Node3D
			var d: float = global_position.distance_to(owner_3d.global_position)
			if d < best_dist:
				best_dist = d
				best = owner_3d
	if best != _nearby_interactable:
		_nearby_interactable = best
		if best != null:
			GameState.set_interact_prompt(str(best.call("get_prompt")))
		else:
			GameState.set_interact_prompt("")
	elif best != null:
		GameState.set_interact_prompt(str(best.call("get_prompt")))
