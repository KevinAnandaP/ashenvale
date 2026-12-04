class_name PlayerController
extends CharacterBody3D
## Third-Person Open-World ARPG Player Controller powered by ModularCharacterRig.
## Milestone 3: Smooth hill-snapping locomotion, Jog/Sprint, Jump (with coyote time),
## Dodge Roll, Scroll-zoom SpringArm orbit camera, Left-Hand Torch toggle [L],
## and surface-aware grass/stone footsteps SFX.

signal pause_toggled(is_paused: bool)
signal map_toggled(is_open: bool)
signal torch_state_changed(enabled: bool)
signal stamina_exhausted_changed(exhausted: bool)

@export var walk_speed: float = 1.55
@export var jog_speed: float = 5.6
@export var sprint_speed: float = 9.2
@export var jump_velocity: float = 6.8
@export var dodge_speed: float = 13.5
@export var turn_speed: float = 11.5

@onready var rig_pivot: Node3D = $RigPivot
@onready var hero_rig: ModularCharacterRig = $RigPivot/ModularCharacterRig
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

var terrain_ref: StylizedTerrain = null

var _yaw: float = 0.0
var _pitch: float = -0.24
var _target_spring_len: float = 5.0

var _is_dodging: bool = false
var _dodge_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3.FORWARD
var _coyote_timer: float = 0.0
var _step_timer: float = 0.0
var _walk_slow_mode: bool = false
var _is_paused: bool = false
var _is_map_open: bool = false
var _stamina_exhausted: bool = false
var _stamina_regen_delay: float = 0.0

var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 2.0


func _gm() -> Node:
	return get_node_or_null("/root/GameManager")


func _sm() -> Node:
	return get_node_or_null("/root/SaveManager")


func _am() -> Node:
	return get_node_or_null("/root/AudioManager")


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(52.0)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var gm: Node = _gm()
	if gm != null:
		hero_rig.apply_profile(
			gm.get("hero_profile") as Dictionary,
			str(gm.get("equipped_weapon_id")),
			str(gm.get("equipped_offhand_id"))
		)


func set_paused(paused: bool) -> void:
	if paused and _is_map_open:
		set_map_open(false)
	_is_paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (_is_paused or _is_map_open) else Input.MOUSE_MODE_CAPTURED
	pause_toggled.emit(paused)


func set_map_open(open: bool) -> void:
	if open and _is_paused:
		return
	if _is_map_open == open:
		return
	_is_map_open = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (_is_paused or _is_map_open) else Input.MOUSE_MODE_CAPTURED
	map_toggled.emit(open)


func is_map_open() -> bool:
	return _is_map_open


func get_facing_yaw() -> float:
	return rig_pivot.rotation.y if rig_pivot != null else _yaw


func toggle_torch() -> void:
	var on: bool = hero_rig.toggle_torch()
	var am: Node = _am()
	if am != null:
		am.call("play_sfx", "fire_cast" if on else "dodge", -8.0)
	torch_state_changed.emit(on)
	var gm: Node = _gm()
	if gm != null:
		gm.call("notify", "Torch lit!" if on else "Torch stowed.")


func get_camera_yaw() -> float:
	return _yaw


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _is_map_open:
			set_map_open(false)
		else:
			set_paused(not _is_paused)
		return

	if event is InputEventKey:
		var mk: InputEventKey = event as InputEventKey
		if mk.pressed and not mk.echo and mk.keycode == KEY_M and not _is_paused:
			set_map_open(not _is_map_open)
			return

	if _is_paused or _is_map_open:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sm: Node = _sm()
		var settings_dict: Dictionary = sm.get("settings") as Dictionary if sm != null else {}
		var sens: float = float(settings_dict.get("mouse_sensitivity", 0.0028))
		_yaw -= mm.relative.x * sens
		_pitch = clampf(_pitch - mm.relative.y * sens, -1.10, 0.55)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_spring_len = clampf(_target_spring_len - 0.45, 2.8, 8.0)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_spring_len = clampf(_target_spring_len + 0.45, 2.8, 8.0)
			elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_L:
				toggle_torch()
			elif key.keycode == KEY_ALT:
				_walk_slow_mode = not _walk_slow_mode
				var gm: Node = _gm()
				if gm != null:
					gm.call("notify", "Movement: Slow Walk" if _walk_slow_mode else "Movement: Normal Jog")
			elif key.keycode == KEY_X:
				var next_sheath: bool = not hero_rig.is_weapons_sheathed()
				hero_rig.set_weapons_sheathed(next_sheath)
				var am: Node = _am()
				if am != null:
					am.call("play_sfx", "dodge", -9.0)
				var gm: Node = _gm()
				if gm != null:
					gm.call("notify", "Weapons sheathed on back." if next_sheath else "Weapons drawn!")


func _physics_process(delta: float) -> void:
	camera_pivot.rotation.y = _yaw
	camera_pivot.rotation.x = _pitch
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_spring_len, 10.0 * delta)

	if _is_paused or _is_map_open:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		hero_rig.set_locomotion_speed(0.0)
		return

	if is_on_floor():
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	var gm: Node = _gm()
	var am: Node = _am()

	# Dodge Roll
	if Input.is_action_just_pressed("dodge") and not _is_dodging and _coyote_timer > 0.0 and not _stamina_exhausted:
		var cur_stam: float = float(gm.get("stamina")) if gm != null else 100.0
		if cur_stam >= 16.0:
			if gm != null:
				gm.set("stamina", maxf(0.0, cur_stam - 16.0))
				gm.emit_signal("stats_changed")
			_stamina_regen_delay = 0.55
			if cur_stam - 16.0 <= 0.1:
				_set_stamina_exhausted(true)
			_start_dodge()

	var is_sprinting: bool = false
	if _is_dodging:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * dodge_speed
		velocity.z = _dodge_dir.z * dodge_speed
		if _dodge_timer <= 0.0:
			_is_dodging = false
	else:
		var move_dir: Vector3 = _get_move_direction()
		var moving: bool = move_dir.length() > 0.08
		var stam_now: float = float(gm.get("stamina")) if gm != null else 100.0
		is_sprinting = moving and Input.is_action_pressed("sprint") and not _stamina_exhausted and stam_now > 0.1
		if is_sprinting and gm != null:
			var next_stam: float = maxf(0.0, stam_now - 7.5 * delta)
			gm.set("stamina", next_stam)
			gm.emit_signal("stats_changed")
			_stamina_regen_delay = 0.55
			if next_stam <= 0.05:
				is_sprinting = false
				_set_stamina_exhausted(true)

		var target_speed: float = sprint_speed if is_sprinting else (walk_speed if _walk_slow_mode else jog_speed)
		if moving:
			velocity.x = move_toward(velocity.x, move_dir.x * target_speed, 34.0 * delta)
			velocity.z = move_toward(velocity.z, move_dir.z * target_speed, 34.0 * delta)
			var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
			rig_pivot.rotation.y = lerp_angle(rig_pivot.rotation.y, target_yaw, turn_speed * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 32.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 32.0 * delta)

		# Jump with coyote time
		if Input.is_action_just_pressed("jump") and _coyote_timer > 0.0:
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			hero_rig.travel("Jump", 0.08)
			if am != null:
				am.call("play_sfx", "jump", -9.0)

		# Locomotion animation + footsteps (3 speeds: Slow Walk 0.35, Jog 0.65, Sprint 1.0)
		if not is_on_floor():
			hero_rig.travel("Jump", 0.12)
		elif moving:
			var loco_val: float = 1.0 if is_sprinting else (0.35 if _walk_slow_mode else 0.65)
			hero_rig.set_locomotion_speed(loco_val)
			_update_footsteps(delta, is_sprinting, _walk_slow_mode and not is_sprinting)
		else:
			hero_rig.set_locomotion_speed(0.0)
			_step_timer = 0.1

	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()

	# Keep player safely inside the 1,280m mountain rim boundary + safety net if terrain height changes
	if terrain_ref != null and terrain_ref.open_world_mode:
		var bound: float = terrain_ref.terrain_size.x * 0.465
		global_position.x = clampf(global_position.x, -bound, bound)
		global_position.z = clampf(global_position.z, -bound, bound)
		var min_y: float = terrain_ref.get_height(global_position.x, global_position.z) - 2.0
		if global_position.y < min_y:
			global_position.y = min_y + 2.5
			velocity.y = 0.0

	# Stamina (with post-spend regen delay + 25% exhaustion recovery threshold so Shift NEVER jiggles!) & Mana regen
	if _stamina_regen_delay > 0.0 and not is_sprinting and not _is_dodging:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)

	if gm != null:
		var changed: bool = false
		var st: float = float(gm.get("stamina"))
		var max_st: float = float(gm.get("max_stamina"))
		var mn: float = float(gm.get("mana"))
		var max_mn: float = float(gm.get("max_mana"))
		if not is_sprinting and not _is_dodging and _stamina_regen_delay <= 0.0 and st < max_st:
			var regen_rate: float = 20.0 if _stamina_exhausted else 26.0
			var next_st: float = minf(max_st, st + regen_rate * delta)
			gm.set("stamina", next_st)
			changed = true
			if _stamina_exhausted and next_st >= max_st * 0.28:
				_set_stamina_exhausted(false)
		if mn < max_mn:
			gm.set("mana", minf(max_mn, mn + 6.0 * delta))
			changed = true
		if changed:
			gm.emit_signal("stats_changed")


func _set_stamina_exhausted(val: bool) -> void:
	if _stamina_exhausted == val:
		return
	_stamina_exhausted = val
	stamina_exhausted_changed.emit(val)


func _get_move_direction() -> Vector3:
	var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if iv.length() < 0.06:
		return Vector3.ZERO
	var cam_basis := Basis(Vector3.UP, _yaw)
	return (cam_basis * Vector3(iv.x, 0.0, iv.y)).normalized()


func _start_dodge() -> void:
	_is_dodging = true
	_dodge_timer = 0.44
	var dir: Vector3 = _get_move_direction()
	if dir.length() < 0.1:
		dir = -rig_pivot.global_transform.basis.z
	_dodge_dir = dir.normalized()
	rig_pivot.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	hero_rig.play_action("Roll", 0.06, 1.35)
	var am: Node = _am()
	if am != null:
		am.call("play_sfx", "dodge", -5.0)


func _update_footsteps(delta: float, sprinting: bool, walking_slow: bool = false) -> void:
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = 0.33 if sprinting else (0.66 if walking_slow else 0.46)
	var on_stone: bool = false
	if global_position.length() < 11.0:
		on_stone = true
	elif terrain_ref != null and terrain_ref.get_trail_mask(global_position.x, global_position.z, 3.0) > 0.45:
		on_stone = true
	var am: Node = _am()
	if am != null:
		var vol: float = -16.5 if walking_slow else -13.0
		am.call("play_sfx", "step_stone" if on_stone else "step_grass", vol, 0.12)
