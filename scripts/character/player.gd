class_name PlayerController
extends CharacterBody3D
## Third-Person Open-World ARPG Player Controller powered by ModularCharacterRig.
## Milestone 3 + 4:
## - 3-tier stride-matched locomotion (Slow Walk, Jog, Sprint), coyote jump, dodge roll
## - Weapon-archetype-matched Light & Heavy movesets (1H Sword, Dagger, Fist, Heavy Axe/Hammer/Polearm, Bow, Staff/Wand)
## - Shield Block & Timed Parry [V] + Shield Dash Bash (RMB while blocking)
## - Class Skills: [R] Ignis Fireball & [T] Stormcall Lightning + Electric Shield
## - [F] Health Potion, [Tab] Weapon Swap, [C] Offhand Swap, [E] Chest/World Interact
## - Hitstop, damped camera shake, and surface-aware grass/stone footsteps SFX.

signal pause_toggled(is_paused: bool)
signal map_toggled(is_open: bool)
signal loadout_toggled(is_open: bool)
signal inventory_requested
signal torch_state_changed(enabled: bool)
signal stamina_exhausted_changed(exhausted: bool)
signal parry_state_updated(parry_cd: float, parry_active: bool, riposte_ready: bool)
signal attuned_skills_updated(cds: PackedFloat32Array, has_melee: bool, has_book: bool, aegis_active: bool, haste_active: bool, is_blocking: bool)
signal buff_state_updated(aegis_timer: float, aegis_shield_hp: float, haste_timer: float)
signal input_mode_changed(using_gamepad: bool)
signal skill_modifier_changed(lt_held: bool)

const PARRY_WINDOW := 0.34
const PARRY_WINDOW_AEGIS := 0.58
const PARRY_COOLDOWN := 0.55
const AEGIS_DURATION := 20.0
const DODGE_STAM_COST := 42.0
const SPRINT_STAM_RATE := 28.0

@export var walk_speed: float = 1.55
@export var jog_speed: float = 5.6
@export var sprint_speed: float = 9.2
@export var block_speed: float = 2.0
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
var _dodge_dir := Vector3.FORWARD
var _coyote_timer: float = 0.0
var _was_on_floor: bool = true
var _walk_slow_mode: bool = false
var _is_paused: bool = false
var _is_map_open: bool = false
var _is_loadout_open: bool = false
var _is_rpg_modal_open: bool = false
var _is_dead: bool = false
var _move_tut_accum: float = 0.0
var _encumbrance_warn_cd: float = 0.0
var _using_gamepad: bool = false
var _lt_held: bool = false
var _rt_latched: bool = false
var _pad_b_held: bool = false
var _pad_b_hold_time: float = 0.0
var _pad_sprint_toggled: bool = false
var _pad_sprint_moved: bool = false
var _pad_sprint_idle_timer: float = 0.0
var _move_analog_mag: float = 1.0
var _locked_target: Node3D = null
var _stamina_exhausted: bool = false
var _stamina_regen_delay: float = 0.0

# Combat state
var _attack_lock_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _pending_hit_timer: float = -1.0
var _pending_attack: Dictionary = {}
var _pending_hit_2_timer: float = -1.0
var _pending_attack_2: Dictionary = {}
var _attack_lunge_vel := Vector3.ZERO
var _attack_target_yaw: float = 0.0
var _buffered_action: String = ""
var _buffered_timer: float = 0.0

var _is_blocking: bool = false
var _parry_window_timer: float = 0.0
var _parry_cd_timer: float = 0.0
var _riposte_timer: float = 0.0
var _electric_shield_timer: float = 0.0
var _haste_timer: float = 0.0
var _aegis_timer: float = 0.0
var _aegis_shield_hp: float = 0.0
var _aegis_regen_accum: float = 0.0
var _aegis_regen_tick: float = 0.0
var _aegis_aura_vfx: BillboardVFX = null
var _lunge_iframe_timer: float = 0.0

var _skill_cds: Dictionary = {}

# Hitstop & camera shake
var _hitstop_timer: float = 0.0
var _cam_shake: float = 0.0

# Interactable proximity tracking
var _nearby_interactable: Node = null
var _last_interact_prompt: String = ""
var _interact_scan_timer: float = 0.0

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
	if hero_rig != null and not hero_rig.footstep_planted.is_connected(_on_footstep_planted):
		hero_rig.footstep_planted.connect(_on_footstep_planted)
	var gm: Node = _gm()
	if gm != null:
		hero_rig.apply_profile(
			gm.get("hero_profile") as Dictionary,
			str(gm.get("equipped_weapon_id")),
			str(gm.get("equipped_offhand_id"))
		)
		if gm.has_signal("weapon_changed") and not gm.is_connected("weapon_changed", _on_equipment_changed):
			gm.connect("weapon_changed", _on_equipment_changed)
		if gm.has_signal("offhand_changed") and not gm.is_connected("offhand_changed", _on_offhand_changed):
			gm.connect("offhand_changed", _on_offhand_changed)
		if gm.has_signal("loadout_changed") and not gm.is_connected("loadout_changed", _on_loadout_changed):
			gm.connect("loadout_changed", _on_loadout_changed)
		if gm.has_signal("item_dropped_in_world") and not gm.is_connected("item_dropped_in_world", _on_item_dropped_in_world):
			gm.connect("item_dropped_in_world", _on_item_dropped_in_world)


func _on_item_dropped_in_world(payload: Dictionary) -> void:
	var fwd: Vector3 = _get_facing_forward()
	var drop_origin: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + fwd * 0.50
	DroppedItem.spawn(get_parent(), drop_origin, fwd, payload)
	var am: Node = _am()
	if am != null:
		am.call("play_sfx", "dodge", -8.0)


func refresh_hero_appearance() -> void:
	var gm: Node = _gm()
	if gm == null or hero_rig == null:
		return
	var was_sheathed: bool = hero_rig.is_weapons_sheathed()
	var was_torch: bool = hero_rig.is_torch_enabled()
	hero_rig.apply_profile(
		gm.get("hero_profile") as Dictionary,
		str(gm.get("equipped_weapon_id")),
		str(gm.get("equipped_offhand_id"))
	)
	if was_sheathed:
		hero_rig.set_weapons_sheathed(true)
	if was_torch and not hero_rig.is_torch_enabled():
		hero_rig.toggle_torch()
		torch_state_changed.emit(true)


func set_rpg_modal_open(open: bool) -> void:
	if open:
		if _is_paused:
			set_paused(false)
		if _is_map_open:
			set_map_open(false)
		if _is_loadout_open:
			set_loadout_open(false)
	_is_rpg_modal_open = open
	_sync_mouse_mode()


func _on_equipment_changed(_wdata: Dictionary) -> void:
	var gm: Node = _gm()
	if gm != null and hero_rig != null:
		hero_rig.equip_weapons(str(gm.get("equipped_weapon_id")), str(gm.get("equipped_offhand_id")))
	_emit_attuned_skills_state()


func _on_offhand_changed(_off_id: String) -> void:
	var gm: Node = _gm()
	if gm != null and hero_rig != null:
		hero_rig.equip_weapons(str(gm.get("equipped_weapon_id")), str(gm.get("equipped_offhand_id")))
	_emit_attuned_skills_state()


func _on_loadout_changed() -> void:
	_emit_attuned_skills_state()


func _has_active_book() -> bool:
	return hero_rig != null and hero_rig.has_book_equipped()


func has_melee_weapon_equipped() -> bool:
	var gm: Node = _gm()
	if gm == null:
		return true
	var w: Dictionary = gm.call("get_equipped_weapon") as Dictionary
	var arch: String = str(w.get("archetype", "melee"))
	var style: String = str(w.get("style", arch))
	return arch != "ranged" and arch != "magic" and style != "bow" and not style.begins_with("staff") and not style.begins_with("wand")


func is_in_combat() -> bool:
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.has_method("is_in_combat") and bool(n.call("is_in_combat")):
			return true
	return false


func is_using_gamepad() -> bool:
	return _using_gamepad


func _set_using_gamepad(val: bool) -> void:
	if _using_gamepad == val:
		return
	_using_gamepad = val
	input_mode_changed.emit(val)
	_scan_nearby_interactables()


func _get_spell_power_mult() -> float:
	if not _has_active_book():
		return 1.0
	var gm: Node = _gm()
	if gm != null and gm.has_method("get_spell_power_mult"):
		return float(gm.call("get_spell_power_mult"))
	return 1.15


func _get_attack_buff_mult() -> float:
	return 1.35 if _aegis_timer > 0.0 else 1.0


func _get_effective_parry_window() -> float:
	return PARRY_WINDOW_AEGIS if _aegis_timer > 0.0 else PARRY_WINDOW


func get_attuned_cooldowns() -> PackedFloat32Array:
	var cds := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var gm: Node = _gm()
	if gm == null:
		return cds
	for i in 4:
		var sid: String = str(gm.call("get_equipped_skill_id", i))
		cds[i] = float(_skill_cds.get(sid, 0.0))
	return cds


func _emit_attuned_skills_state() -> void:
	attuned_skills_updated.emit(
		get_attuned_cooldowns(),
		has_melee_weapon_equipped(),
		_has_active_book(),
		_aegis_timer > 0.05,
		_haste_timer > 0.05,
		_is_blocking
	)


func _emit_buff_state() -> void:
	buff_state_updated.emit(_aegis_timer, _aegis_shield_hp, _haste_timer)


func set_paused(paused: bool) -> void:
	if paused and _is_map_open:
		set_map_open(false)
	if paused and _is_loadout_open:
		set_loadout_open(false)
	_is_paused = paused
	_sync_mouse_mode()
	pause_toggled.emit(paused)


func set_map_open(open: bool) -> void:
	if open and _is_paused:
		return
	if open and _is_loadout_open:
		set_loadout_open(false)
	if _is_map_open == open:
		return
	_is_map_open = open
	_sync_mouse_mode()
	map_toggled.emit(open)


func set_loadout_open(open: bool) -> void:
	if open:
		if _is_dead:
			return
		if is_in_combat():
			var gm: Node = _gm()
			var am: Node = _am()
			if gm != null:
				gm.call("notify", "Cannot change Equipped Skills while in combat!")
			if am != null:
				am.call("play_ui", "error", -5.0)
			return
		if _is_map_open:
			set_map_open(false)
		if _is_paused:
			set_paused(false)
	if _is_loadout_open == open:
		return
	_is_loadout_open = open
	_sync_mouse_mode()
	loadout_toggled.emit(open)


func is_loadout_open() -> bool:
	return _is_loadout_open


func _sync_mouse_mode() -> void:
	var menu_open: bool = _is_paused or _is_map_open or _is_loadout_open or _is_rpg_modal_open or _is_dead
	if menu_open:
		_pad_sprint_toggled = false
		_pad_sprint_moved = false
		_pad_sprint_idle_timer = 0.0
	else:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu_open else Input.MOUSE_MODE_CAPTURED


func is_map_open() -> bool:
	return _is_map_open


func get_facing_yaw() -> float:
	return rig_pivot.rotation.y if rig_pivot != null else _yaw


func is_torch_enabled() -> bool:
	return hero_rig.is_torch_enabled() if hero_rig != null else false


func is_weapons_sheathed() -> bool:
	return hero_rig.is_weapons_sheathed() if hero_rig != null else false


func restore_saved_orientation(cam_yaw: float, face_yaw: float, torch_on: bool, sheathed: bool) -> void:
	_yaw = cam_yaw
	camera_pivot.rotation.y = _yaw
	if rig_pivot != null:
		rig_pivot.rotation.y = face_yaw
	if hero_rig != null:
		hero_rig.set_weapons_sheathed(sheathed)
		if torch_on and not hero_rig.is_torch_enabled():
			hero_rig.toggle_torch()
			torch_state_changed.emit(true)


func toggle_torch() -> void:
	var on: bool = hero_rig.toggle_torch()
	_emit_attuned_skills_state()
	var am: Node = _am()
	if am != null:
		am.call("play_sfx", "fire_cast" if on else "dodge", -8.0)
	torch_state_changed.emit(on)
	var gm: Node = _gm()
	if gm != null:
		gm.call("notify", "Torch lit!" if on else "Torch stowed.")


func get_camera_yaw() -> float:
	return _yaw


func add_camera_shake(amount: float) -> void:
	_cam_shake = minf(0.45, _cam_shake + amount)


func trigger_hitstop(duration: float = 0.045) -> void:
	_hitstop_timer = maxf(_hitstop_timer, duration)


func is_dead() -> bool:
	return _is_dead


func respawn_at(pos: Vector3) -> void:
	_is_dead = false
	_clear_lock_on()
	_attack_lock_timer = 0.0
	_pending_hit_timer = -1.0
	_pending_hit_2_timer = -1.0
	_pending_attack = {}
	_pending_attack_2 = {}
	_buffered_action = ""
	_buffered_timer = 0.0
	_is_blocking = false
	_parry_window_timer = 0.0
	_parry_cd_timer = 0.0
	_riposte_timer = 0.0
	_aegis_timer = 0.0
	_aegis_shield_hp = 0.0
	_aegis_regen_accum = 0.0
	_aegis_regen_tick = 0.0
	if _aegis_aura_vfx != null and is_instance_valid(_aegis_aura_vfx):
		_aegis_aura_vfx.queue_free()
	_aegis_aura_vfx = null
	_lunge_iframe_timer = 0.0
	_skill_cds.clear()
	parry_state_updated.emit(0.0, false, false)
	_emit_attuned_skills_state()
	_emit_buff_state()
	_is_dodging = false
	_pad_sprint_toggled = false
	_pad_sprint_moved = false
	_pad_sprint_idle_timer = 0.0
	velocity = Vector3.ZERO
	global_position = pos
	var gm: Node = _gm()
	if gm != null and gm.has_method("restore_full_vitals"):
		gm.call("restore_full_vitals")
	if hero_rig != null:
		hero_rig.travel("Idle", 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func take_damage(amount: int, hit_dir: Vector3 = Vector3.ZERO, kind: String = "normal", attacker: Node = null) -> void:
	if _is_dead:
		return
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	# Invulnerable during Dodge Roll i-frames or Phantom Lunge dash i-frames!
	if (_is_dodging and _dodge_timer > 0.14) or _lunge_iframe_timer > 0.0:
		DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.85, 0.0), "DODGE", "parry")
		return
	# Active Perfect Parry window (from [B] Parry swipe OR timed [V] tap) —
	# Staggers melee/heavy attackers, REFLECTS enemy projectiles, restores Stamina+MP, and primes a 2x RIPOSTE!
	if _parry_window_timer > 0.0:
		if am != null:
			am.call("play_sfx_pitched", "parry", 0.0, 1.06, 0.05)
		var spark_pos: Vector3 = hero_rig.get_left_hand_world_pos() if hero_rig.has_shield_equipped() else hero_rig.get_right_hand_world_pos()
		BillboardVFX.spawn(get_parent(), "parry_spark", spark_pos, 1.45)
		BillboardVFX.spawn(get_parent(), "sanctuary_ring", spark_pos, 0.92)
		add_camera_shake(0.20)
		trigger_hitstop(0.072)

		# Reset parry cooldown immediately (Sekiro-style chain parries!) & prime 2.0s RIPOSTE!
		_parry_cd_timer = 0.0
		_parry_window_timer = 0.0
		_riposte_timer = 2.2
		_attack_lock_timer = 0.0
		parry_state_updated.emit(0.0, false, true)

		var st_now: float = float(gm.get("stamina"))
		var max_st: float = float(gm.get("max_stamina"))
		var mn_now: float = float(gm.get("mana"))
		var max_mn: float = float(gm.get("max_mana"))
		gm.set("stamina", minf(max_st, st_now + 55.0))
		gm.set("mana", minf(max_mn, mn_now + 30.0))
		gm.emit_signal("stats_changed")
		gm.emit_signal("tutorial_event", "parry")

		if kind == "projectile" or kind == "fire" or kind == "arcane" or kind == "starlight":
			# Reflect incoming projectile straight back at the caster for 2x damage!
			DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.0, 0.0), "DEFLECT!", "parry")
			var refl_kind: String = "fireball" if kind == "fire" else ("star_bolt" if kind == "starlight" else ("arcane_bolt" if kind == "arcane" else "arrow_b"))
			var refl_dir: Vector3 = -hit_dir.normalized() if hit_dir.length_squared() > 0.01 else _get_facing_forward()
			if attacker != null and is_instance_valid(attacker) and attacker is Node3D:
				var target_pt: Vector3 = (attacker as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
				refl_dir = (target_pt - spark_pos).normalized()
			CombatProjectile.launch(get_parent(), refl_kind, spark_pos + refl_dir * 0.45, refl_dir, maxi(20, amount * 2), self, false, true)
		else:
			DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.0, 0.0), "PERFECT PARRY!", "parry")
			if attacker != null and is_instance_valid(attacker) and attacker.has_method("on_parried_by_player"):
				attacker.call("on_parried_by_player")
		return

	var final_dmg: float = float(amount)
	if _aegis_timer > 0.0:
		# Aegis Blessing Shield Buff: 30% damage reduction + Arcane Barrier absorption!
		final_dmg *= 0.70
		if _aegis_shield_hp > 0.0:
			var absorbed: float = minf(_aegis_shield_hp, final_dmg)
			_aegis_shield_hp = maxf(0.0, _aegis_shield_hp - absorbed)
			final_dmg = maxf(0.0, final_dmg - absorbed)
			_emit_buff_state()
			if final_dmg <= 0.5:
				if am != null:
					am.call("play_sfx_pitched", "block", -4.0, 1.24, 0.05)
				BillboardVFX.spawn(get_parent(), "parry_spark", global_position + Vector3(0.0, 1.15, 0.0), 0.95)
				DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.9, 0.0), "SHIELD!", "starlight")
				return
	if _is_blocking:
		var has_sh: bool = hero_rig.has_shield_equipped()
		final_dmg *= 0.22 if has_sh else 0.45
		if has_sh:
			var sc: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
			var off_id: String = str(gm.get("equipped_offhand_id"))
			var sh_def: float = float((sc.get(off_id, {}) as Dictionary).get("defense", 6))
			final_dmg = maxf(1.0, final_dmg - sh_def * 0.25)
		_spend_stamina(35.0 if has_sh else 50.0)
		if am != null:
			am.call("play_sfx", "block", -3.0)
		BillboardVFX.spawn(get_parent(), "parry_spark", hero_rig.get_left_hand_world_pos(), 0.9)
		DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.85, 0.0), "BLOCK -%d" % int(ceil(final_dmg)), "normal")
	else:
		if _electric_shield_timer > 0.0:
			final_dmg *= 0.65
		if am != null:
			am.call("play_sfx", "player_hurt", -4.0)
		if _attack_lock_timer <= 0.05:
			hero_rig.play_action("Hurt", 0.06)
		DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.85, 0.0), "-%d" % int(ceil(final_dmg)), "crit")
		add_camera_shake(0.18)

	var next_hp: float = maxf(0.0, float(gm.get("hp")) - ceil(final_dmg))
	gm.set("hp", next_hp)
	gm.emit_signal("stats_changed")
	if hit_dir.length_squared() > 0.01:
		var push_scale: float = 1.6 if _is_blocking else 4.2
		velocity.x += hit_dir.x * push_scale
		velocity.z += hit_dir.z * push_scale
	if next_hp <= 0.0:
		_is_dead = true
		_clear_lock_on()
		_is_blocking = false
		_aegis_timer = 0.0
		_aegis_shield_hp = 0.0
		if _aegis_aura_vfx != null and is_instance_valid(_aegis_aura_vfx):
			_aegis_aura_vfx.queue_free()
		_aegis_aura_vfx = null
		_emit_buff_state()
		_attack_lock_timer = 0.0
		_pending_hit_timer = -1.0
		_pending_hit_2_timer = -1.0
		_buffered_action = ""
		hero_rig.play_action("Death", 0.1)
		if am != null:
			am.call("play_sfx", "enemy_death", -3.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		gm.emit_signal("player_died")


func _unhandled_input(event: InputEvent) -> void:
	# Auto-detect Xbox Gamepad vs Keyboard/Mouse for live adaptive HUD glyphs!
	if event is InputEventJoypadButton:
		_set_using_gamepad(true)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.24:
			_set_using_gamepad(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_set_using_gamepad(false)

	if _is_rpg_modal_open:
		return

	# Pause / Back menu dismissal (Keyboard Esc + Xbox Start/B)
	if event.is_action_pressed("pause"):
		if _is_loadout_open:
			set_loadout_open(false)
		elif _is_map_open:
			set_map_open(false)
		else:
			set_paused(not _is_paused)
		return

	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed:
			var lt_open: bool = Input.get_joy_axis(jb.device, JOY_AXIS_TRIGGER_LEFT) >= 0.40
			if jb.button_index == JOY_BUTTON_START:
				if _is_loadout_open:
					set_loadout_open(false)
				elif _is_map_open:
					set_map_open(false)
				else:
					set_paused(not _is_paused)
				return
			elif jb.button_index == JOY_BUTTON_BACK and not _is_paused and not _is_dead:
				if lt_open:
					inventory_requested.emit()
				else:
					set_map_open(not _is_map_open)
				return
			elif jb.button_index == JOY_BUTTON_B and (_is_loadout_open or _is_map_open or _is_paused):
				if _is_loadout_open:
					set_loadout_open(false)
				elif _is_map_open:
					set_map_open(false)
				elif _is_paused:
					set_paused(false)
				return

	if event is InputEventKey:
		var mk: InputEventKey = event as InputEventKey
		if mk.pressed and not mk.echo:
			if mk.keycode == KEY_M and not _is_paused and not _is_dead:
				set_map_open(not _is_map_open)
				return
			elif mk.keycode == KEY_K and not _is_paused and not _is_dead:
				set_loadout_open(not _is_loadout_open)
				return
			elif mk.keycode == KEY_I and not _is_paused and not _is_dead:
				inventory_requested.emit()
				return

	if _is_paused or _is_map_open or _is_loadout_open or _is_rpg_modal_open or _is_dead:
		return

	# Native Xbox Controller Combat & Exploration Controls!
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		var lt_now: bool = Input.get_joy_axis(jb.device, JOY_AXIS_TRIGGER_LEFT) >= 0.40
		if jb.pressed:
			if lt_now:
				# Hold LT + Face Button -> Cast your 4 Attuned Skills! (LT + D-Pad Up -> Torch)
				if jb.button_index == JOY_BUTTON_X:
					_try_attuned_slot(0)
					return
				elif jb.button_index == JOY_BUTTON_Y:
					_try_attuned_slot(1)
					return
				elif jb.button_index == JOY_BUTTON_B:
					_try_attuned_slot(2)
					return
				elif jb.button_index == JOY_BUTTON_A:
					_try_attuned_slot(3)
					return
				elif jb.button_index == JOY_BUTTON_DPAD_UP:
					toggle_torch()
					return
				elif jb.button_index == JOY_BUTTON_DPAD_LEFT:
					var next_sheath: bool = not hero_rig.is_weapons_sheathed()
					hero_rig.set_weapons_sheathed(next_sheath)
					_emit_attuned_skills_state()
					var am_s: Node = _am()
					if am_s != null:
						am_s.call("play_sfx", "dodge", -9.0)
					var gm_s: Node = _gm()
					if gm_s != null:
						gm_s.call("notify", "Weapons sheathed on back." if next_sheath else "Weapons drawn!")
					return
				elif jb.button_index == JOY_BUTTON_DPAD_RIGHT:
					var ow: Node = get_tree().get_first_node_in_group("open_world")
					if ow != null and ow.has_method("advance_time_of_day"):
						ow.call("advance_time_of_day", 0.14)
					return
				elif jb.button_index == JOY_BUTTON_DPAD_DOWN:
					# Cycle 3rd-person camera zoom distance cleanly on Xbox (Close / Standard / Wide)!
					if _target_spring_len < 4.2:
						_target_spring_len = 5.0
					elif _target_spring_len < 6.0:
						_target_spring_len = 6.8
					else:
						_target_spring_len = 3.5
					var am_z: Node = _am()
					if am_z != null:
						am_z.call("play_ui", "cursor", -9.0)
					return
			match jb.button_index:
				JOY_BUTTON_RIGHT_SHOULDER:
					_try_light_attack()
					return
				JOY_BUTTON_LEFT_SHOULDER:
					# Tap LB cancels late attack recovery for crisp Sekiro-style Deflect Parry!
					if _attack_lock_timer > 0.0 and _attack_lock_timer <= 0.28:
						_try_active_parry()
					return
				JOY_BUTTON_A:
					_try_jump()
					return
				JOY_BUTTON_B:
					_pad_b_held = true
					_pad_b_hold_time = 0.0
					return
				JOY_BUTTON_X:
					if _nearby_interactable != null and is_instance_valid(_nearby_interactable):
						_try_interact()
					else:
						_try_light_attack()
					return
				JOY_BUTTON_Y:
					if _nearby_interactable != null and is_instance_valid(_nearby_interactable):
						_try_interact()
					else:
						_try_heavy_attack()
					return
				JOY_BUTTON_LEFT_STICK:
					_pad_sprint_toggled = not _pad_sprint_toggled
					_pad_sprint_moved = false
					_pad_sprint_idle_timer = 0.0
					return
				JOY_BUTTON_RIGHT_STICK:
					_toggle_lock_on()
					return
				JOY_BUTTON_DPAD_RIGHT:
					_try_swap_weapon()
					return
				JOY_BUTTON_DPAD_LEFT:
					_try_swap_offhand()
					return
				JOY_BUTTON_DPAD_UP:
					_try_use_potion()
					return
				JOY_BUTTON_DPAD_DOWN:
					set_loadout_open(true)
					return
		else:
			if jb.button_index == JOY_BUTTON_B:
				var was_quick_tap: bool = _pad_b_held and _pad_b_hold_time < 0.24
				_pad_b_held = false
				_pad_b_hold_time = 0.0
				if was_quick_tap:
					_try_dodge_roll()
				return
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sm: Node = _sm()
		var settings_dict: Dictionary = sm.get("settings") as Dictionary if sm != null else {}
		var sens: float = float(settings_dict.get("mouse_sensitivity", 0.0028))
		if _locked_target == null:
			_yaw -= mm.relative.x * sens
		_pitch = clampf(_pitch - mm.relative.y * sens, -1.10, 0.55)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_MIDDLE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_toggle_lock_on()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_spring_len = clampf(_target_spring_len - 0.45, 2.8, 8.0)
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_spring_len = clampf(_target_spring_len + 0.45, 2.8, 8.0)
				return
			elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return

	# Keyboard & Mouse Combat Inputs (when mouse is captured in live play!)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.is_action_pressed("attack_light"):
			_try_light_attack()
			return
		if event.is_action_pressed("attack_heavy"):
			_try_heavy_attack()
			return
		if event.is_action_pressed("use_potion"):
			_try_use_potion()
			return
		if event.is_action_pressed("swap_weapon"):
			_try_swap_weapon()
			return
		if event.is_action_pressed("interact"):
			_try_interact()
			return

	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				if key.keycode == KEY_1:
					_try_attuned_slot(0)
					return
				elif key.keycode == KEY_2:
					_try_attuned_slot(1)
					return
				elif key.keycode == KEY_3:
					_try_attuned_slot(2)
					return
				elif key.keycode == KEY_4:
					_try_attuned_slot(3)
					return
				elif key.keycode == KEY_G:
					_toggle_lock_on()
					return
				elif key.keycode == KEY_B:
					_try_active_parry()
					return
				elif key.keycode == KEY_R or key.keycode == KEY_T or key.keycode == KEY_Z or key.keycode == KEY_Y or key.keycode == KEY_H:
					var gm_h: Node = _gm()
					if gm_h != null:
						gm_h.call("notify", "Skills use Attuned Slots [1-4]! Press [K] out of combat to change Loadout.")
					return
			if key.keycode == KEY_L:
				toggle_torch()
			elif key.keycode == KEY_C:
				_try_swap_offhand()
			elif key.keycode == KEY_ALT:
				_walk_slow_mode = not _walk_slow_mode
				var gm: Node = _gm()
				if gm != null:
					gm.call("notify", "Movement: Slow Walk" if _walk_slow_mode else "Movement: Normal Jog")
			elif key.keycode == KEY_X:
				var next_sheath: bool = not hero_rig.is_weapons_sheathed()
				hero_rig.set_weapons_sheathed(next_sheath)
				_emit_attuned_skills_state()
				var am: Node = _am()
				if am != null:
					am.call("play_sfx", "dodge", -9.0)
				var gm: Node = _gm()
				if gm != null:
					gm.call("notify", "Weapons sheathed on back." if next_sheath else "Weapons drawn!")


func _physics_process(delta: float) -> void:
	# Soft Target Lock-On camera tracking (auto-clears on death or distance > 30m)
	if _locked_target != null:
		if not is_instance_valid(_locked_target) or (_locked_target.has_method("is_alive") and not bool(_locked_target.call("is_alive"))) or global_position.distance_to(_locked_target.global_position) > 30.0:
			_clear_lock_on()
		else:
			var lock_pt: Vector3 = _locked_target.call("get_lock_point") as Vector3 if _locked_target.has_method("get_lock_point") else (_locked_target.global_position + Vector3(0.0, 1.1, 0.0))
			var to_t: Vector3 = lock_pt - (global_position + Vector3(0.0, 1.4, 0.0))
			var flat_d: float = Vector2(to_t.x, to_t.z).length()
			if flat_d > 0.35:
				var desired_yaw: float = atan2(-to_t.x, -to_t.z)
				_yaw = lerp_angle(_yaw, desired_yaw, 10.0 * delta)
				var desired_pitch: float = clampf(atan2(to_t.y, flat_d) - 0.14, -0.68, 0.24)
				_pitch = lerpf(_pitch, desired_pitch, 6.0 * delta)

	# Damped camera shake + smooth spring orbit
	camera_pivot.rotation.y = _yaw
	camera_pivot.rotation.x = _pitch
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_spring_len, 10.0 * delta)
	if _cam_shake > 0.001:
		camera.h_offset = randf_range(-_cam_shake, _cam_shake)
		camera.v_offset = randf_range(-_cam_shake, _cam_shake)
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.45)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		return

	if _is_paused or _is_map_open or _is_loadout_open or _is_rpg_modal_open:
		_pad_b_held = false
		_pad_b_hold_time = 0.0
		if _lt_held:
			_lt_held = false
			skill_modifier_changed.emit(false)
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		hero_rig.set_locomotion_speed(0.0)
		return

	# Xbox Right-Stick Camera Look + LT Skill Modifier + RT Heavy Trigger Polling
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		var dev: int = pads[0]
		var r_stick := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		var r_len: float = r_stick.length()
		if r_len > 0.16:
			_set_using_gamepad(true)
			var norm_r: float = clampf((r_len - 0.16) / 0.84, 0.0, 1.0)
			var r_vec: Vector2 = r_stick.normalized() * (norm_r * norm_r)
			var sm_pad: Node = _sm()
			var sdict: Dictionary = sm_pad.get("settings") as Dictionary if sm_pad != null else {}
			var pad_sens: float = float(sdict.get("mouse_sensitivity", 0.0028)) * 1080.0
			if _locked_target == null:
				_yaw -= r_vec.x * pad_sens * delta
			_pitch = clampf(_pitch - r_vec.y * pad_sens * 0.78 * delta, -1.10, 0.55)

		var lt_now: bool = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) >= 0.40
		if lt_now != _lt_held:
			_lt_held = lt_now
			if _lt_held:
				_set_using_gamepad(true)
			skill_modifier_changed.emit(_lt_held)

		var rt_val: float = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT)
		if rt_val >= 0.50 and not _rt_latched:
			_rt_latched = true
			_set_using_gamepad(true)
			_try_heavy_attack()
		elif rt_val < 0.25:
			_rt_latched = false

		if _pad_b_held:
			_pad_b_hold_time += delta

	# Crisp combat hitstop freeze frame
	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		return

	# Tick unified skill cooldowns & buff timers
	var skills_dirty: bool = false
	var buff_dirty: bool = false
	if not _skill_cds.is_empty():
		var cd_keys: Array = _skill_cds.keys()
		for k in cd_keys:
			var rem: float = float(_skill_cds[k]) - delta
			if rem <= 0.0:
				_skill_cds.erase(k)
			else:
				_skill_cds[k] = rem
			skills_dirty = true
	if _haste_timer > 0.0:
		_haste_timer = maxf(0.0, _haste_timer - delta)
		skills_dirty = true
		buff_dirty = true
	if _aegis_timer > 0.0:
		_aegis_timer = maxf(0.0, _aegis_timer - delta)
		skills_dirty = true
		buff_dirty = true
		if _aegis_timer <= 0.0:
			_aegis_shield_hp = 0.0
			if _aegis_aura_vfx != null and is_instance_valid(_aegis_aura_vfx):
				_aegis_aura_vfx.queue_free()
			_aegis_aura_vfx = null
	if _lunge_iframe_timer > 0.0:
		_lunge_iframe_timer = maxf(0.0, _lunge_iframe_timer - delta)
	if _electric_shield_timer > 0.0:
		_electric_shield_timer = maxf(0.0, _electric_shield_timer - delta)
	if _attack_lock_timer > 0.0:
		_attack_lock_timer = maxf(0.0, _attack_lock_timer - delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_step = 0
	var parry_dirty: bool = false
	if _parry_window_timer > 0.0:
		_parry_window_timer = maxf(0.0, _parry_window_timer - delta)
		parry_dirty = true
	if _parry_cd_timer > 0.0:
		_parry_cd_timer = maxf(0.0, _parry_cd_timer - delta)
		parry_dirty = true
	if _riposte_timer > 0.0:
		_riposte_timer = maxf(0.0, _riposte_timer - delta)
		parry_dirty = true
	if parry_dirty:
		parry_state_updated.emit(_parry_cd_timer, _parry_window_timer > 0.0, _riposte_timer > 0.0)
	if buff_dirty:
		_emit_buff_state()

	# Trigger pending attack hit frames cleanly mid-swing (supports single & multi-hit spin finishers!)
	if _pending_hit_timer >= 0.0:
		_pending_hit_timer -= delta
		if _pending_hit_timer <= 0.0:
			_pending_hit_timer = -1.0
			_execute_attack_payload(_pending_attack)
			_pending_attack = {}
	if _pending_hit_2_timer >= 0.0:
		_pending_hit_2_timer -= delta
		if _pending_hit_2_timer <= 0.0:
			_pending_hit_2_timer = -1.0
			_execute_attack_payload(_pending_attack_2)
			_pending_attack_2 = {}

	# Tick ARPG input buffer and fire seamlessly the instant the combo/recovery window opens!
	if _buffered_timer > 0.0:
		_buffered_timer -= delta
		if _buffered_timer <= 0.0:
			_buffered_action = ""
	if not _buffered_action.is_empty() and not _is_dodging and _attack_lock_timer <= 0.02:
		var next_act: String = _buffered_action
		_buffered_action = ""
		_buffered_timer = 0.0
		if next_act == "light":
			_try_light_attack()
		elif next_act == "heavy":
			_try_heavy_attack()
		elif next_act == "slot_0":
			_try_attuned_slot(0)
		elif next_act == "slot_1":
			_try_attuned_slot(1)
		elif next_act == "slot_2":
			_try_attuned_slot(2)
		elif next_act == "slot_3":
			_try_attuned_slot(3)

	# Block / Timed-Parry stance ([V] on KB or [LB] on Xbox Controller!)
	var lb_held: bool = (not pads.is_empty()) and Input.is_joy_button_pressed(pads[0], JOY_BUTTON_LEFT_SHOULDER)
	var want_block: bool = (Input.is_action_pressed("block_parry") or lb_held) and not _is_dodging and _attack_lock_timer <= 0.0 and is_on_floor()
	if want_block != _is_blocking:
		_is_blocking = want_block
		skills_dirty = true
		if _is_blocking:
			if hero_rig.is_weapons_sheathed():
				hero_rig.set_weapons_sheathed(false)
			if _parry_cd_timer <= 0.0:
				_parry_window_timer = _get_effective_parry_window()
				_parry_cd_timer = PARRY_COOLDOWN
				parry_state_updated.emit(_parry_cd_timer, true, _riposte_timer > 0.0)
				hero_rig.play_action("Parry_Deflect", 0.05, 1.45)
				var spark_pt: Vector3 = hero_rig.get_left_hand_world_pos() if hero_rig.has_shield_equipped() else hero_rig.get_right_hand_world_pos()
				BillboardVFX.spawn(get_parent(), "parry_spark", spark_pt, 0.55)
			else:
				hero_rig.travel("Block", 0.08)
			var am_b: Node = _am()
			if am_b != null:
				am_b.call("play_sfx_pitched", "block", -8.0, 1.28, 0.05)
	if skills_dirty:
		_emit_attuned_skills_state()

	if is_on_floor():
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	var gm: Node = _gm()
	var am: Node = _am()

	# Keyboard Dodge Roll ([Q] / [Ctrl]; Xbox uses quick tap on [B]!)
	if Input.is_action_just_pressed("dodge"):
		_try_dodge_roll()

	var is_sprinting: bool = false
	if _is_dodging:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * dodge_speed
		velocity.z = _dodge_dir.z * dodge_speed
		if _dodge_timer <= 0.0:
			_is_dodging = false
	elif _attack_lock_timer > 0.0:
		# Smooth whip-turn toward camera aim & attack lunge momentum during swing
		rig_pivot.rotation.y = lerp_angle(rig_pivot.rotation.y, _attack_target_yaw, 18.0 * delta)
		velocity.x = move_toward(velocity.x, _attack_lunge_vel.x, 28.0 * delta)
		velocity.z = move_toward(velocity.z, _attack_lunge_vel.z, 28.0 * delta)
		_attack_lunge_vel = _attack_lunge_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	else:
		var enc_tier: String = str(gm.call("get_encumbrance_tier")) if gm != null else "Light"
		var is_overweight: bool = (enc_tier == "Overencumbered")
		var weight_spd_mult: float = 0.58 if is_overweight else (0.88 if enc_tier == "Heavy" else 1.0)
		if _encumbrance_warn_cd > 0.0:
			_encumbrance_warn_cd = maxf(0.0, _encumbrance_warn_cd - delta)

		var move_dir: Vector3 = _get_move_direction()
		var moving: bool = move_dir.length() > 0.08
		if moving and _move_tut_accum < 1.2:
			_move_tut_accum += delta
			if _move_tut_accum >= 1.2 and gm != null:
				gm.emit_signal("tutorial_event", "move")
		if _pad_sprint_toggled:
			if _is_blocking or _stamina_exhausted or is_overweight:
				_pad_sprint_toggled = false
				_pad_sprint_moved = false
				_pad_sprint_idle_timer = 0.0
			elif moving:
				_pad_sprint_moved = true
				_pad_sprint_idle_timer = 0.0
			else:
				_pad_sprint_idle_timer += delta
				var stop_grace: float = 0.18 if _pad_sprint_moved else 0.75
				if _pad_sprint_idle_timer >= stop_grace:
					_pad_sprint_toggled = false
					_pad_sprint_moved = false
					_pad_sprint_idle_timer = 0.0
		var stam_now: float = float(gm.get("stamina")) if gm != null else 100.0
		var pad_sprint: bool = _pad_sprint_toggled or (_pad_b_held and _pad_b_hold_time >= 0.24)
		var want_sprint: bool = Input.is_action_pressed("sprint") or pad_sprint
		if is_overweight and moving and want_sprint and _encumbrance_warn_cd <= 0.0 and gm != null:
			_encumbrance_warn_cd = 3.0
			gm.call("notify", "Overencumbered! Drop items in Inventory to sprint & roll.")
		is_sprinting = moving and want_sprint and not is_overweight and not _is_blocking and not _stamina_exhausted and stam_now > 0.1
		if is_sprinting and gm != null:
			gm.emit_signal("tutorial_event", "sprint")
			var next_stam: float = maxf(0.0, stam_now - SPRINT_STAM_RATE * delta)
			gm.set("stamina", next_stam)
			gm.emit_signal("stats_changed")
			_stamina_regen_delay = 0.82
			if next_stam <= 0.05:
				is_sprinting = false
				_pad_sprint_toggled = false
				_set_stamina_exhausted(true)

		var haste_move: float = 1.35 if _haste_timer > 0.0 else 1.0
		var analog_walk: bool = _walk_slow_mode or (_move_analog_mag < 0.52)
		var target_speed: float = (block_speed if _is_blocking else (sprint_speed if is_sprinting else (walk_speed if analog_walk else jog_speed))) * haste_move * weight_spd_mult
		var block_strafe: bool = _is_blocking and _locked_target != null and is_instance_valid(_locked_target)
		if moving:
			velocity.x = move_toward(velocity.x, move_dir.x * target_speed, 34.0 * delta)
			velocity.z = move_toward(velocity.z, move_dir.z * target_speed, 34.0 * delta)
			var target_yaw: float = _yaw if block_strafe else atan2(-move_dir.x, -move_dir.z)
			rig_pivot.rotation.y = lerp_angle(rig_pivot.rotation.y, target_yaw, turn_speed * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 32.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 32.0 * delta)
			if block_strafe:
				rig_pivot.rotation.y = lerp_angle(rig_pivot.rotation.y, _yaw, turn_speed * delta)

		# Jump with coyote time
		if Input.is_action_just_pressed("jump"):
			_try_jump()

		# Locomotion animation (footstep SFX fires automatically on exact boot-plant frames!)
		if not is_on_floor():
			hero_rig.travel("Jump", 0.12)
		elif _is_blocking:
			if _parry_window_timer <= 0.0:
				if moving:
					hero_rig.travel("Block_Walk", 0.12, 1.15)
				else:
					hero_rig.travel("Block", 0.12)
		elif moving:
			var loco_val: float = 1.0 if is_sprinting else (0.35 if analog_walk else 0.65)
			hero_rig.set_locomotion_speed(loco_val)
		else:
			hero_rig.set_locomotion_speed(0.0)

	var pre_slide_vy: float = velocity.y
	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()

	# Crisp boot landing thud when touching down from a jump or drop
	var now_on_floor: bool = is_on_floor()
	if now_on_floor and not _was_on_floor and pre_slide_vy < -2.2:
		_on_footstep_planted(true, 0.95)
	_was_on_floor = now_on_floor

	# Keep player safely inside the 1,280m mountain rim boundary + safety net if terrain height changes
	if terrain_ref != null and terrain_ref.open_world_mode:
		var bound: float = terrain_ref.terrain_size.x * 0.465
		global_position.x = clampf(global_position.x, -bound, bound)
		global_position.z = clampf(global_position.z, -bound, bound)
		var min_y: float = terrain_ref.get_height(global_position.x, global_position.z) - 2.0
		if global_position.y < min_y:
			global_position.y = min_y + 2.5
			velocity.y = 0.0

	# Scan nearby interactables (Loot Chests, NPCs) at ~8 Hz
	_interact_scan_timer += delta
	if _interact_scan_timer >= 0.12:
		_interact_scan_timer = 0.0
		_scan_nearby_interactables()

	# Stamina & Mana regeneration
	if _stamina_regen_delay > 0.0 and not is_sprinting and not _is_dodging and _attack_lock_timer <= 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)

	if gm != null:
		var changed: bool = false
		var st: float = float(gm.get("stamina"))
		var max_st: float = float(gm.get("max_stamina"))
		var mn: float = float(gm.get("mana"))
		var max_mn: float = float(gm.get("max_mana"))
		if not is_sprinting and not _is_dodging and _attack_lock_timer <= 0.0 and _stamina_regen_delay <= 0.0 and st < max_st:
			# Souls-style Stamina Regen: slower when exhausted or holding Guard!
			var base_regen: float = 14.0 if _is_blocking else (28.0 if _stamina_exhausted else 46.0)
			var regen_rate: float = base_regen * (2.0 if _haste_timer > 0.0 else 1.0)
			var next_st: float = minf(max_st, st + regen_rate * delta)
			gm.set("stamina", next_st)
			changed = true
			if _stamina_exhausted and next_st >= max_st * 0.28:
				_set_stamina_exhausted(false)
		if mn < max_mn:
			# Souls-balanced slow passive Mana Regen (Parries & Melee hits actively restore Mana!)
			var mana_regen: float = 7.5 if _has_active_book() else 4.5
			gm.set("mana", minf(max_mn, mn + mana_regen * delta))
			changed = true
		if _aegis_timer > 0.0:
			# Aegis Blessing continuous Health Regeneration (+6.5% Max HP/s) with periodic visual heal ticks!
			var cur_hp: float = float(gm.get("hp"))
			var max_h: float = float(gm.get("max_hp"))
			if cur_hp < max_h - 0.1:
				var gain_hp: float = minf(max_h - cur_hp, max_h * 0.065 * delta)
				gm.set("hp", cur_hp + gain_hp)
				_aegis_regen_accum += gain_hp
				changed = true
			_aegis_regen_tick += delta
			if _aegis_regen_tick >= 1.5:
				_aegis_regen_tick = 0.0
				if _aegis_regen_accum >= 1.0:
					DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.05, 0.0), "+%d HP" % int(round(_aegis_regen_accum)), "heal")
					_aegis_regen_accum = 0.0
		if changed:
			gm.emit_signal("stats_changed")


func _try_dodge_roll() -> void:
	if _is_dodging or _coyote_timer <= 0.0 or _stamina_exhausted:
		return
	var gm: Node = _gm()
	if gm != null:
		var tier: String = str(gm.call("get_encumbrance_tier"))
		if tier == "Overencumbered":
			gm.call("notify", "Too heavy to Dodge Roll! Drop items in Inventory.")
			var am_w: Node = _am()
			if am_w != null:
				am_w.call("play_ui", "error", -8.0)
			return
	var roll_cost: float = DODGE_STAM_COST * (1.20 if (gm != null and str(gm.call("get_encumbrance_tier")) == "Heavy") else 1.0)
	var cur_stam: float = float(gm.get("stamina")) if gm != null else 100.0
	if cur_stam < roll_cost:
		var am_e: Node = _am()
		if am_e != null:
			am_e.call("play_ui", "error", -9.0)
		return
	if gm != null:
		gm.set("stamina", maxf(0.0, cur_stam - roll_cost))
		gm.emit_signal("stats_changed")
		gm.emit_signal("tutorial_event", "dodge")
	_stamina_regen_delay = 0.82
	if cur_stam - roll_cost <= 0.1:
		_set_stamina_exhausted(true)
	_attack_lock_timer = 0.0
	_pending_hit_timer = -1.0
	_pending_hit_2_timer = -1.0
	_pending_attack = {}
	_pending_attack_2 = {}
	_buffered_action = ""
	_buffered_timer = 0.0
	_is_blocking = false
	_start_dodge()


func _try_jump() -> void:
	if _is_dodging or _attack_lock_timer > 0.0 or _coyote_timer <= 0.0 or _is_blocking:
		return
	velocity.y = jump_velocity
	_coyote_timer = 0.0
	hero_rig.travel("Jump", 0.08)
	var am_j: Node = _am()
	if am_j != null:
		am_j.call("play_sfx", "jump", -9.0)


# ==============================================================================
# WEAPON-MATCHED COMBAT MOVESETS (Light, Heavy, Shield Bash, Skills, Potions)
# ==============================================================================

func _try_light_attack() -> void:
	if _is_dodging or _attack_lock_timer > 0.04:
		if _attack_lock_timer <= 0.34 or _is_dodging:
			_buffered_action = "light"
			_buffered_timer = 0.28
		return
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)
	_is_blocking = false

	var w: Dictionary = gm.call("get_equipped_weapon") as Dictionary
	var arch: String = str(w.get("archetype", "melee"))
	var style: String = str(w.get("style", arch))
	var wid: String = str(w.get("id", "sword_a"))
	var w_range: float = float(w.get("range", 2.5))

	# Attack in the direction the character is facing (or steering / locked target), never forced to camera front!
	_attack_target_yaw = _resolve_attack_yaw()
	var aim_fwd: Vector3 = _get_attack_forward()
	_pending_hit_2_timer = -1.0
	_pending_attack_2 = {}
	gm.emit_signal("tutorial_event", "light_attack")

	if style == "bow" or arch == "ranged":
		if not _spend_stamina(16.0):
			return
		hero_rig.play_action("Bow_Shoot", 0.07, 1.35)
		_attack_lock_timer = 0.34
		_attack_lunge_vel = Vector3.ZERO
		if am != null:
			am.call("play_sfx", "bow_shoot", -4.0)
		var arrow_kind: String = "arrow_b" if wid == "bow_b" else "arrow_a"
		_pending_hit_timer = 0.08
		_pending_attack = {
			"mode": "projectile",
			"proj_kind": arrow_kind,
			"damage": int(gm.call("get_attack_damage", 1.0)),
		}
		return

	if arch == "magic" or style.begins_with("staff") or style.begins_with("wand"):
		var sp_mult: float = _get_spell_power_mult()
		var haste_spd: float = 1.20 if _haste_timer > 0.0 else 1.0
		var mana_cost: float = 4.0 if style == "wand_ember" else (7.0 if style == "staff_star" else 5.0)
		var mana_now: float = float(gm.get("mana"))
		var dmg_mult: float = (1.0 if mana_now >= mana_cost else 0.55) * sp_mult
		if mana_now >= mana_cost:
			gm.set("mana", maxf(0.0, mana_now - mana_cost))
			gm.emit_signal("stats_changed")
		_attack_lunge_vel = Vector3.ZERO

		if style == "staff_nature":
			# Elderwood Staff LMB: Emerald Briar Thorn Bolt!
			hero_rig.play_action("Spell_Light", 0.07, 1.24 * haste_spd)
			_attack_lock_timer = 0.38 / haste_spd
			if am != null:
				am.call("play_sfx", "spell_cast", -6.0)
			_pending_hit_timer = 0.12 / haste_spd
			_pending_attack = {
				"mode": "projectile",
				"proj_kind": "nature_bolt",
				"damage": int(gm.call("get_attack_damage", dmg_mult * 1.05)),
			}
		elif style == "staff_star":
			# Starlight Staff LMB: Twin Cosmic Starlight Lances!
			hero_rig.play_action("Spell_Light", 0.07, 1.20 * haste_spd)
			_attack_lock_timer = 0.40 / haste_spd
			if am != null:
				am.call("play_sfx", "electric_cast", -7.5)
			_pending_hit_timer = 0.12 / haste_spd
			_pending_attack = {
				"mode": "star_twin",
				"damage": int(gm.call("get_attack_damage", dmg_mult * 0.68)),
			}
		elif style == "wand_ember":
			# Ember Wand LMB: Rapid-Fire Blazing Ember Darts!
			hero_rig.play_action("Spell_Light", 0.06, 1.48 * haste_spd)
			_attack_lock_timer = 0.26 / haste_spd
			if am != null:
				am.call("play_sfx", "fire_cast", -7.0)
			_pending_hit_timer = 0.09 / haste_spd
			_pending_attack = {
				"mode": "projectile",
				"proj_kind": "ember_bolt",
				"damage": int(gm.call("get_attack_damage", dmg_mult * 0.92)),
			}
		else:
			hero_rig.play_action("Spell_Light", 0.07, 1.24 * haste_spd)
			_attack_lock_timer = 0.38 / haste_spd
			if am != null:
				am.call("play_sfx", "spell_cast", -6.0)
			_pending_hit_timer = 0.12 / haste_spd
			_pending_attack = {
				"mode": "projectile",
				"proj_kind": "arcane_bolt",
				"damage": int(gm.call("get_attack_damage", dmg_mult)),
			}
		return

	# Melee / Katana / Greatsword / Dagger / Fist / Claw / Axe / Hammer / Spear / Halberd combos!
	var stam_cost: float = 16.0 if style == "dagger" else (18.0 if (style == "fist" or style == "claw") else (26.0 if arch == "heavy" or style == "greatsword" else 20.0))
	if not _spend_stamina(stam_cost):
		return

	var anim_state: String = "Attack_A"
	var blend_t: float = 0.08
	var speed_scale: float = 1.14
	var lock_dur: float = 0.36
	var hit_delay: float = 0.18
	var dmg_mult: float = 1.0
	var lunge_spd: float = 3.2
	var arc_cos: float = 0.26
	var crit_chance: float = 0.15
	var swing_sfx: String = "sword_swing"
	var is_finisher: bool = false
	var double_hit_delay: float = -1.0
	var double_hit_mult: float = 0.0

	if style == "dagger":
		var step: int = _combo_step % 4
		if step == 0:
			anim_state = "Dagger_A"; speed_scale = 1.42; lock_dur = 0.27; hit_delay = 0.14; dmg_mult = 0.95; lunge_spd = 4.0; crit_chance = 0.28; blend_t = 0.07
		elif step == 1:
			anim_state = "Dagger_B"; speed_scale = 1.45; lock_dur = 0.29; hit_delay = 0.15; dmg_mult = 1.08; lunge_spd = 4.2; crit_chance = 0.34; blend_t = 0.05
		elif step == 2:
			anim_state = "Dagger_C"; speed_scale = 1.38; lock_dur = 0.30; hit_delay = 0.16; dmg_mult = 1.22; lunge_spd = 4.6; crit_chance = 0.40; blend_t = 0.06
		else:
			anim_state = "Dagger_D"; speed_scale = 1.35; lock_dur = 0.50; hit_delay = 0.22; dmg_mult = 0.85; double_hit_delay = 0.37; double_hit_mult = 1.10; lunge_spd = 5.4; crit_chance = 0.55; is_finisher = true; blend_t = 0.08
	elif style == "fist" or style == "claw":
		var is_claw: bool = style == "claw"
		var step: int = _combo_step % (4 if is_claw else 3)
		swing_sfx = "sword_swing" if is_claw else "heavy_swing"
		if step == 0:
			anim_state = "Fist_A"; speed_scale = 1.25; lock_dur = 0.30; hit_delay = 0.14; dmg_mult = 1.0; lunge_spd = 3.6; crit_chance = 0.20; blend_t = 0.08
		elif step == 1:
			anim_state = "Fist_B"; speed_scale = 1.25; lock_dur = 0.34; hit_delay = 0.20; dmg_mult = 1.15; lunge_spd = 4.0; crit_chance = 0.24; blend_t = 0.07
		elif step == 2:
			anim_state = "Fist_C"; speed_scale = 1.20; lock_dur = 0.38; hit_delay = 0.22; dmg_mult = 1.35; lunge_spd = 4.6; crit_chance = 0.35; is_finisher = not is_claw; blend_t = 0.07
		else:
			anim_state = "Claw_Rip"; speed_scale = 1.28; lock_dur = 0.52; hit_delay = 0.25; dmg_mult = 0.90; double_hit_delay = 0.39; double_hit_mult = 1.20; lunge_spd = 5.5; crit_chance = 0.50; is_finisher = true; blend_t = 0.08
	elif style == "axe":
		var step: int = _combo_step % 3
		swing_sfx = "heavy_swing"
		arc_cos = 0.08
		if step == 0:
			anim_state = "Axe_Chop"; speed_scale = 1.05; lock_dur = 0.48; hit_delay = 0.20; dmg_mult = 1.18; lunge_spd = 3.2; crit_chance = 0.20; blend_t = 0.10
		elif step == 1:
			anim_state = "Heavy_A"; speed_scale = 1.04; lock_dur = 0.58; hit_delay = 0.36; dmg_mult = 1.32; lunge_spd = 3.8; crit_chance = 0.24; blend_t = 0.09
		else:
			anim_state = "Heavy_B"; speed_scale = 1.06; lock_dur = 0.70; hit_delay = 0.56; dmg_mult = 1.60; lunge_spd = 4.4; arc_cos = -0.20; crit_chance = 0.38; is_finisher = true; blend_t = 0.08
	elif style == "hammer":
		var step: int = _combo_step % 3
		swing_sfx = "heavy_swing"
		arc_cos = 0.0
		if step == 0:
			anim_state = "Heavy_A"; speed_scale = 0.94; lock_dur = 0.60; hit_delay = 0.40; dmg_mult = 1.24; lunge_spd = 3.0; crit_chance = 0.18; blend_t = 0.10
		elif step == 1:
			anim_state = "Axe_Chop"; speed_scale = 0.92; lock_dur = 0.54; hit_delay = 0.24; dmg_mult = 1.38; lunge_spd = 3.4; crit_chance = 0.25; blend_t = 0.10
		else:
			anim_state = "Sword_Spin"; speed_scale = 0.96; lock_dur = 0.68; hit_delay = 0.40; dmg_mult = 1.65; lunge_spd = 4.2; arc_cos = -0.25; crit_chance = 0.40; is_finisher = true; blend_t = 0.10
	elif style == "spear":
		var step: int = _combo_step % 3
		if step == 0:
			anim_state = "Polearm_Thrust"; speed_scale = 1.32; lock_dur = 0.44; hit_delay = 0.14; dmg_mult = 1.12; lunge_spd = 5.4; arc_cos = 0.45; crit_chance = 0.25; blend_t = 0.08
		elif step == 1:
			anim_state = "Sword_Spin"; speed_scale = 1.18; lock_dur = 0.52; hit_delay = 0.32; dmg_mult = 1.24; lunge_spd = 3.6; arc_cos = 0.10; crit_chance = 0.24; blend_t = 0.09
		else:
			anim_state = "Heavy_B"; speed_scale = 1.14; lock_dur = 0.64; hit_delay = 0.50; dmg_mult = 1.50; lunge_spd = 4.2; arc_cos = -0.20; crit_chance = 0.38; is_finisher = true; swing_sfx = "heavy_swing"; blend_t = 0.08
	elif style == "halberd":
		var step: int = _combo_step % 3
		swing_sfx = "heavy_swing"
		if step == 0:
			anim_state = "Heavy_A"; speed_scale = 1.10; lock_dur = 0.54; hit_delay = 0.34; dmg_mult = 1.20; lunge_spd = 3.4; arc_cos = -0.10; crit_chance = 0.20; blend_t = 0.09
		elif step == 1:
			anim_state = "Axe_Chop"; speed_scale = 1.04; lock_dur = 0.50; hit_delay = 0.21; dmg_mult = 1.36; lunge_spd = 3.8; arc_cos = 0.15; crit_chance = 0.28; blend_t = 0.09
		else:
			anim_state = "Heavy_B"; speed_scale = 1.06; lock_dur = 0.70; hit_delay = 0.56; dmg_mult = 1.65; lunge_spd = 4.4; arc_cos = -0.30; crit_chance = 0.42; is_finisher = true; blend_t = 0.08
	elif style == "greatsword":
		var step: int = _combo_step % 3
		swing_sfx = "heavy_swing"
		arc_cos = 0.05
		if step == 0:
			anim_state = "Heavy_A"; speed_scale = 1.08; lock_dur = 0.54; hit_delay = 0.35; dmg_mult = 1.20; lunge_spd = 3.6; crit_chance = 0.22; blend_t = 0.09
		elif step == 1:
			anim_state = "Heavy_B"; speed_scale = 1.14; lock_dur = 0.66; hit_delay = 0.52; dmg_mult = 1.38; lunge_spd = 4.2; crit_chance = 0.28; blend_t = 0.07
		else:
			anim_state = "Attack_C"; speed_scale = 1.02; lock_dur = 0.86; hit_delay = 0.28; dmg_mult = 0.90; double_hit_delay = 0.64; double_hit_mult = 1.32; lunge_spd = 4.8; arc_cos = -0.20; crit_chance = 0.48; is_finisher = true; blend_t = 0.08
	elif style == "katana":
		var step: int = _combo_step % 3
		if step == 0:
			anim_state = "Attack_A"; speed_scale = 1.30; lock_dur = 0.30; hit_delay = 0.17; dmg_mult = 1.05; lunge_spd = 4.2; crit_chance = 0.28; blend_t = 0.06
		elif step == 1:
			anim_state = "Attack_B"; speed_scale = 1.32; lock_dur = 0.35; hit_delay = 0.18; dmg_mult = 1.20; lunge_spd = 4.5; crit_chance = 0.34; blend_t = 0.05
		else:
			anim_state = "Attack_C"; speed_scale = 1.34; lock_dur = 0.68; hit_delay = 0.21; dmg_mult = 0.85; double_hit_delay = 0.49; double_hit_mult = 1.28; lunge_spd = 5.4; arc_cos = 0.08; crit_chance = 0.55; is_finisher = true; blend_t = 0.05
	else:
		# Classic 1H Swords: buttery seamless A -> B -> Double-Slash C combo!
		var step: int = _combo_step % 3
		if step == 0:
			anim_state = "Attack_A"; speed_scale = 1.14; lock_dur = 0.34; hit_delay = 0.20; dmg_mult = 1.0; lunge_spd = 3.2; crit_chance = 0.15; blend_t = 0.08
		elif step == 1:
			anim_state = "Attack_B"; speed_scale = 1.14; lock_dur = 0.40; hit_delay = 0.21; dmg_mult = 1.15; lunge_spd = 3.5; crit_chance = 0.20; blend_t = 0.06
		else:
			anim_state = "Attack_C"; speed_scale = 1.22; lock_dur = 0.76; hit_delay = 0.24; dmg_mult = 0.78; double_hit_delay = 0.55; double_hit_mult = 1.18; lunge_spd = 4.4; arc_cos = 0.08; crit_chance = 0.45; is_finisher = true; blend_t = 0.06

	_combo_step += 1
	_combo_reset_timer = 1.05
	hero_rig.play_action(anim_state, blend_t, speed_scale)
	_attack_lock_timer = lock_dur
	_attack_lunge_vel = aim_fwd * lunge_spd
	if am != null:
		am.call("play_sfx", swing_sfx, -4.5)

	_pending_hit_timer = hit_delay
	_pending_attack = {
		"mode": "melee",
		"damage": int(gm.call("get_attack_damage", dmg_mult)),
		"range": w_range,
		"arc_cos": arc_cos,
		"is_heavy": (is_finisher and double_hit_delay < 0.0) or arch == "heavy" or style == "greatsword",
		"crit_chance": crit_chance,
		"archetype": style,
	}
	if double_hit_delay > 0.0:
		_pending_hit_2_timer = double_hit_delay
		_pending_attack_2 = {
			"mode": "melee",
			"damage": int(gm.call("get_attack_damage", double_hit_mult)),
			"range": w_range + 0.35,
			"arc_cos": minf(arc_cos, 0.0),
			"is_heavy": true,
			"crit_chance": minf(0.95, crit_chance + 0.15),
			"archetype": style,
		}


func _try_heavy_attack() -> void:
	if _is_dodging or _attack_lock_timer > 0.04:
		if _attack_lock_timer <= 0.36 or _is_dodging:
			_buffered_action = "heavy"
			_buffered_timer = 0.28
		return
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)

	_attack_target_yaw = _resolve_attack_yaw()
	var aim_fwd: Vector3 = _get_attack_forward()
	_pending_hit_2_timer = -1.0
	_pending_attack_2 = {}
	gm.emit_signal("tutorial_event", "heavy_attack")

	# Shield Dash Bash when pressing Heavy while Blocking with a Shield!
	if _is_blocking and hero_rig.has_shield_equipped():
		if not _spend_stamina(34.0):
			return
		_is_blocking = false
		hero_rig.play_action("Shield_Dash", 0.08, 1.15)
		_attack_lock_timer = 0.52
		_attack_lunge_vel = aim_fwd * 8.5
		if am != null:
			am.call("play_sfx", "heavy_swing", -3.0)
		_pending_hit_timer = 0.18
		_pending_attack = {
			"mode": "melee",
			"damage": int(gm.call("get_attack_damage", 1.35)),
			"range": 2.8,
			"arc_cos": 0.0,
			"is_heavy": true,
			"crit_chance": 0.35,
			"archetype": "shield_bash",
		}
		return

	_is_blocking = false
	var w: Dictionary = gm.call("get_equipped_weapon") as Dictionary
	var arch: String = str(w.get("archetype", "melee"))
	var style: String = str(w.get("style", arch))
	var w_range: float = float(w.get("range", 2.6))

	if style == "bow" or arch == "ranged":
		if not _spend_stamina(34.0):
			return
		hero_rig.play_action("Bow_Heavy", 0.09, 1.55)
		_attack_lock_timer = 0.58
		_attack_lunge_vel = -aim_fwd * 2.2
		if am != null:
			am.call("play_sfx", "bow_shoot", -2.5)
			am.call("play_sfx", "fire_cast", -7.0)
		_pending_hit_timer = 0.25
		_pending_attack = {
			"mode": "volley",
			"damage": int(gm.call("get_attack_damage", 1.35)),
		}
		return

	if arch == "magic" or style.begins_with("staff") or style.begins_with("wand"):
		var sp_mult: float = _get_spell_power_mult()
		var haste_spd: float = 1.20 if _haste_timer > 0.0 else 1.0
		var req_mp: float = 22.0 if style == "staff_star" else (15.0 if style == "wand_ember" else 16.0)
		var mana_now: float = float(gm.get("mana"))
		if mana_now < req_mp:
			gm.call("notify", "Not enough Mana (%d MP needed)!" % int(req_mp))
			if am != null:
				am.call("play_ui", "error", -6.0)
			return
		gm.set("mana", maxf(0.0, mana_now - req_mp))
		gm.emit_signal("stats_changed")
		_attack_lunge_vel = Vector3.ZERO

		if style == "staff_nature":
			# Elderwood Staff RMB: Wildwood Briar Eruption (AoE Nature Tendrils + Lifedrain Heal!)
			hero_rig.play_action("Spell_Channel", 0.08, 1.20 * haste_spd)
			_attack_lock_timer = 0.54 / haste_spd
			if am != null:
				am.call("play_sfx", "spell_cast", -3.0)
				am.call("play_sfx", "buff_aura", -7.0)
			_pending_hit_timer = 0.22 / haste_spd
			_pending_attack = {
				"mode": "briar_eruption",
				"damage": int(gm.call("get_attack_damage", 1.85 * sp_mult)),
			}
		elif style == "staff_star":
			# Starlight Staff RMB: Celestial Starfall (3 Sky-to-Ground Cosmic Meteors!)
			hero_rig.play_action("Spell_Channel", 0.08, 1.15 * haste_spd)
			_attack_lock_timer = 0.62 / haste_spd
			if am != null:
				am.call("play_sfx", "electric_cast", -2.5)
				am.call("play_sfx", "buff_aura", -6.5)
			_pending_hit_timer = 0.24 / haste_spd
			_pending_attack = {
				"mode": "starfall",
				"damage": int(gm.call("get_attack_damage", 1.15 * sp_mult)),
			}
		elif style == "wand_ember":
			# Ember Wand RMB: 3-Spread Molten Magma Wave!
			hero_rig.play_action("Spell_Heavy", 0.08, 1.32 * haste_spd)
			_attack_lock_timer = 0.50 / haste_spd
			if am != null:
				am.call("play_sfx", "fire_cast", -2.5)
			_pending_hit_timer = 0.22 / haste_spd
			_pending_attack = {
				"mode": "magma_wave",
				"damage": int(gm.call("get_attack_damage", 1.10 * sp_mult)),
			}
		else:
			hero_rig.play_action("Spell_Heavy", 0.09, 1.24 * haste_spd)
			_attack_lock_timer = 0.56 / haste_spd
			if am != null:
				am.call("play_sfx", "spell_cast", -3.0)
			_pending_hit_timer = 0.24 / haste_spd
			_pending_attack = {
				"mode": "projectile",
				"proj_kind": "arcane_heavy",
				"damage": int(gm.call("get_attack_damage", 1.85 * sp_mult)),
			}
		return

	if not _spend_stamina(38.0):
		return

	var anim_state: String = "Sword_Dash"
	var speed_sc: float = 1.18
	var lock_dur: float = 0.60
	var hit_delay: float = 0.14
	var dmg_mult: float = 1.75
	var lunge_spd: float = 7.0
	var arc_cos: float = 0.10
	var crit_c: float = 0.42
	var double_hit_delay: float = -1.0
	var double_hit_mult: float = 0.0
	var ground_slam: bool = false

	if style == "katana":
		anim_state = "Sword_Dash"; speed_sc = 1.38; lock_dur = 0.52; hit_delay = 0.11; dmg_mult = 0.90; double_hit_delay = 0.29; double_hit_mult = 1.28; lunge_spd = 9.2; arc_cos = 0.05; crit_c = 0.65
	elif style == "dagger":
		anim_state = "Dagger_Heavy"; speed_sc = 1.46; lock_dur = 0.48; hit_delay = 0.11; dmg_mult = 0.85; double_hit_delay = 0.27; double_hit_mult = 1.15; lunge_spd = 8.8; arc_cos = 0.15; crit_c = 0.85
	elif style == "claw":
		anim_state = "Claw_Rip"; speed_sc = 1.22; lock_dur = 0.56; hit_delay = 0.26; dmg_mult = 0.95; double_hit_delay = 0.42; double_hit_mult = 1.25; lunge_spd = 6.5; arc_cos = -0.15; crit_c = 0.55
	elif style == "fist":
		anim_state = "Fist_Heavy"; speed_sc = 1.22; lock_dur = 0.54; hit_delay = 0.31; dmg_mult = 1.85; lunge_spd = 6.0; arc_cos = -0.25; crit_c = 0.45; ground_slam = true
	elif style == "spear":
		anim_state = "Fist_Heavy"; speed_sc = 1.18; lock_dur = 0.54; hit_delay = 0.28; dmg_mult = 1.95; lunge_spd = 8.4; arc_cos = 0.30; crit_c = 0.65
	elif style == "hammer":
		anim_state = "Heavy_Smash"; speed_sc = 0.98; lock_dur = 0.86; hit_delay = 0.55; dmg_mult = 2.25; lunge_spd = 4.6; arc_cos = -1.0; crit_c = 0.50; ground_slam = true
	elif style == "axe" or style == "halberd" or style == "greatsword":
		anim_state = "Heavy_Smash"; speed_sc = 1.10; lock_dur = 0.80; hit_delay = 0.50; dmg_mult = 2.15; lunge_spd = 5.2; arc_cos = -0.35; crit_c = 0.50; ground_slam = true
	else:
		# Classic 1H Sword: Sword Dash double cross-slash!
		anim_state = "Sword_Dash"; speed_sc = 1.18; lock_dur = 0.62; hit_delay = 0.13; dmg_mult = 0.82; double_hit_delay = 0.34; double_hit_mult = 1.18; lunge_spd = 7.0; arc_cos = 0.08; crit_c = 0.42

	_combo_step = 0
	hero_rig.play_action(anim_state, 0.08, speed_sc)
	_attack_lock_timer = lock_dur
	_attack_lunge_vel = aim_fwd * lunge_spd
	if am != null:
		am.call("play_sfx", "heavy_swing", -2.5)

	_pending_hit_timer = hit_delay
	_pending_attack = {
		"mode": "melee",
		"damage": int(gm.call("get_attack_damage", dmg_mult)),
		"range": w_range + (0.95 if ground_slam else 0.65),
		"arc_cos": arc_cos,
		"is_heavy": true,
		"crit_chance": crit_c,
		"archetype": style,
		"ground_slam": ground_slam,
	}
	if double_hit_delay > 0.0:
		_pending_hit_2_timer = double_hit_delay
		_pending_attack_2 = {
			"mode": "melee",
			"damage": int(gm.call("get_attack_damage", double_hit_mult)),
			"range": w_range + 0.75,
			"arc_cos": minf(arc_cos, 0.0),
			"is_heavy": true,
			"crit_chance": minf(0.95, crit_c + 0.15),
			"archetype": style,
			"ground_slam": false,
		}


# ==============================================================================
# SOULS-LIKE 4-SLOT ATTUNED SKILL SYSTEM ([1]-[4] on KB, LT + X/Y/B/A on Xbox)
# ==============================================================================

func _try_attuned_slot(slot_idx: int) -> void:
	if _is_dodging or _attack_lock_timer > 0.06:
		if _attack_lock_timer <= 0.34 or _is_dodging:
			_buffered_action = "slot_%d" % slot_idx
			_buffered_timer = 0.28
		return
	var gm: Node = _gm()
	if gm == null:
		return
	var sid: String = str(gm.call("get_equipped_skill_id", slot_idx))
	if sid.is_empty():
		return
	_cast_skill_by_id(sid)


func _ensure_book_for_spell() -> bool:
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return false
	if not bool(gm.call("has_book_equipped")):
		var swap_hint: String = "[D-Pad Left]" if _using_gamepad else "[C]"
		gm.call("notify", "Equip a Spellbook off-hand %s to cast Grimoire Spells!" % swap_hint)
		if am != null:
			am.call("play_ui", "error", -8.0)
		return false
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)
	# Keep handheld Torch lit while channeling Grimoire spells so players never lose light in the dark!
	_emit_attuned_skills_state()
	return hero_rig.has_book_equipped()


func _ensure_melee_for_skill() -> bool:
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return false
	if not has_melee_weapon_equipped():
		var swap_hint: String = "[D-Pad Right]" if _using_gamepad else "[Tab]"
		gm.call("notify", "Equip a Melee weapon %s to use Martial Skills!" % swap_hint)
		if am != null:
			am.call("play_ui", "error", -8.0)
		return false
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)
	return true


func _cast_skill_by_id(sid: String) -> void:
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	var sdata: Dictionary = gm.call("get_skill_data", sid) as Dictionary
	if sdata.is_empty():
		return

	if bool(sdata.get("requires_book", false)) and not _ensure_book_for_spell():
		return
	if bool(sdata.get("requires_melee", false)) and not _ensure_melee_for_skill():
		return

	if float(_skill_cds.get(sid, 0.0)) > 0.05:
		if am != null:
			am.call("play_ui", "error", -8.0)
		return

	var sname: String = str(sdata.get("name", sid))
	var cost_type: String = str(sdata.get("cost_type", "mana"))
	var cost_val: float = float(sdata.get("cost", 30.0))
	var cd_val: float = float(sdata.get("cooldown", 6.0))

	if sid == "arcane_mend":
		var cur_h: float = float(gm.get("hp"))
		var max_h: float = float(gm.get("max_hp"))
		if cur_h >= max_h - 0.5:
			gm.call("notify", "Health is already full!")
			return

	if cost_type == "stamina":
		if not _spend_stamina(cost_val):
			if am != null:
				am.call("play_ui", "error", -7.0)
			return
	else:
		var mana_now: float = float(gm.get("mana"))
		if mana_now < cost_val:
			gm.call("notify", "Not enough Mana for %s (%d MP)!" % [sname, int(cost_val)])
			if am != null:
				am.call("play_ui", "error", -6.0)
			return
		gm.set("mana", maxf(0.0, mana_now - cost_val))
		gm.emit_signal("stats_changed")

	_is_blocking = false
	_skill_cds[sid] = cd_val
	_attack_target_yaw = _resolve_attack_yaw()
	var aim_fwd: Vector3 = _get_attack_forward()
	_pending_hit_2_timer = -1.0
	_pending_attack_2 = {}

	match sid:
		"cyclone_slash":
			hero_rig.play_action("Sword_Spin", 0.07, 1.38)
			_attack_lock_timer = 0.56
			_attack_lunge_vel = aim_fwd * 4.5
			if am != null:
				am.call("play_sfx", "heavy_swing", -2.0)
			BillboardVFX.spawn(get_parent(), "wheel_slash", global_position + Vector3(0.0, 1.05, 0.0), 1.35)
			add_camera_shake(0.11)
			_pending_hit_timer = 0.14
			_pending_attack = {
				"mode": "melee", "damage": int(gm.call("get_attack_damage", 1.35)),
				"range": 4.2, "arc_cos": -1.0, "is_heavy": true,
				"crit_chance": 0.35, "archetype": "cyclone", "extra_vfx": "wheel_slash",
			}
			_pending_hit_2_timer = 0.34
			_pending_attack_2 = {
				"mode": "melee", "damage": int(gm.call("get_attack_damage", 1.60)),
				"range": 4.4, "arc_cos": -1.0, "is_heavy": true,
				"crit_chance": 0.50, "archetype": "cyclone", "extra_vfx": "wheel_slash",
			}
		"phantom_lunge":
			hero_rig.play_action("Sword_Dash", 0.06, 1.48)
			_attack_lock_timer = 0.50
			_lunge_iframe_timer = 0.28
			_attack_lunge_vel = aim_fwd * 15.5
			if am != null:
				am.call("play_sfx", "dodge", -4.0)
				am.call("play_sfx", "sword_swing", -2.0)
			BillboardVFX.spawn(get_parent(), "dash_flash", global_position + Vector3(0.0, 1.15, 0.0) + aim_fwd * 1.1, 1.25)
			add_camera_shake(0.12)
			_pending_hit_timer = 0.12
			_pending_attack = {
				"mode": "melee", "damage": int(gm.call("get_attack_damage", 1.30)),
				"range": 3.8, "arc_cos": 0.10, "is_heavy": true,
				"crit_chance": 0.65, "archetype": "lunge", "extra_vfx": "dash_flash",
			}
			_pending_hit_2_timer = 0.30
			_pending_attack_2 = {
				"mode": "melee", "damage": int(gm.call("get_attack_damage", 1.90)),
				"range": 4.0, "arc_cos": -0.15, "is_heavy": true,
				"crit_chance": 0.80, "archetype": "lunge",
			}
		"guardbreaker_slam":
			hero_rig.play_action("Heavy_Smash", 0.07, 1.24)
			_attack_lock_timer = 0.72
			_attack_lunge_vel = aim_fwd * 6.4
			if am != null:
				am.call("play_sfx", "heavy_swing", -1.5)
			_pending_hit_timer = 0.42
			_pending_attack = {
				"mode": "melee", "damage": int(gm.call("get_attack_damage", 2.75)),
				"range": 5.0, "arc_cos": -1.0, "is_heavy": true,
				"crit_chance": 0.55, "archetype": "hammer", "ground_slam": true,
				"dmg_kind": "breaker", "extra_vfx": "breaker_impact",
			}
		"ignis_fireball":
			hero_rig.play_action("Skill_Fire", 0.08, 1.30)
			_attack_lock_timer = 0.48
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "fire_cast", -2.5)
			add_camera_shake(0.08)
			_pending_hit_timer = 0.24
			_pending_attack = {
				"mode": "projectile", "proj_kind": "fireball",
				"damage": int(gm.call("get_attack_damage", 2.35 * _get_spell_power_mult())),
			}
		"stormcall":
			_electric_shield_timer = 4.5
			hero_rig.play_action("Skill_Storm", 0.08, 1.15)
			_attack_lock_timer = 0.50
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "electric_cast", -2.5)
				am.call("play_sfx", "buff_aura", -6.0)
			var shield_vfx: BillboardVFX = BillboardVFX.spawn(self, "electric_shield", global_position + Vector3(0.0, 1.15, 0.0), 1.05, 4.5)
			if shield_vfx != null:
				shield_vfx.position = Vector3(0.0, 1.15, 0.0)
			_pending_hit_timer = 0.24
			_pending_attack = {
				"mode": "lightning",
				"damage": int(gm.call("get_attack_damage", 2.55 * _get_spell_power_mult())),
			}
		"arcane_mend":
			var cur_hp: float = float(gm.get("hp"))
			var max_h: float = float(gm.get("max_hp"))
			var heal_amt: float = round(max_h * 0.40 * _get_spell_power_mult())
			var next_hp: float = minf(max_h, cur_hp + heal_amt)
			var gained: int = int(round(next_hp - cur_hp))
			gm.set("hp", next_hp)
			gm.emit_signal("stats_changed")
			hero_rig.play_action("Spell_Channel", 0.08, 1.25)
			_attack_lock_timer = 0.44
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "heal", -2.0)
				am.call("play_sfx", "buff_aura", -5.5)
			BillboardVFX.spawn(get_parent(), "sanctuary_ring", global_position + Vector3(0.0, 1.05, 0.0), 1.35)
			BillboardVFX.spawn(get_parent(), "spell_mend", global_position + Vector3(0.0, 1.15, 0.0), 1.3)
			DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.05, 0.0), "+%d HP" % gained, "heal")
			gm.call("notify", "Arcane Mend restored +%d HP!" % gained)
		"windstep_haste":
			_haste_timer = 7.0
			_emit_buff_state()
			hero_rig.play_action("Spell_Channel", 0.07, 1.35)
			_attack_lock_timer = 0.36
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "buff_aura", -2.5)
				am.call("play_sfx", "jump", -6.0)
			var aura: BillboardVFX = BillboardVFX.spawn(self, "haste_aura", global_position + Vector3(0.0, 1.05, 0.0), 1.05, 7.0)
			if aura != null:
				aura.position = Vector3(0.0, 1.05, 0.0)
			DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.05, 0.0), "HASTE!", "nature")
			gm.call("notify", "Windstep Haste active (7s): +35% Speed & 2x Stamina Regen!")
		"void_singularity":
			hero_rig.play_action("Spell_Channel", 0.08, 1.12)
			_attack_lock_timer = 0.56
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "spell_cast", -2.0)
				am.call("play_sfx", "buff_aura", -5.0)
			_pending_hit_timer = 0.26
			_pending_attack = {
				"mode": "void_vortex",
				"damage": int(gm.call("get_attack_damage", 2.85 * _get_spell_power_mult())),
			}
		"aegis_blessing":
			_aegis_timer = AEGIS_DURATION
			_aegis_shield_hp = round(60.0 * _get_spell_power_mult())
			_aegis_regen_accum = 0.0
			_aegis_regen_tick = 0.0
			_emit_buff_state()
			hero_rig.play_action("Spell_Channel", 0.07, 1.30)
			_attack_lock_timer = 0.38
			_attack_lunge_vel = Vector3.ZERO
			if am != null:
				am.call("play_sfx", "buff_aura", -1.5)
				am.call("play_sfx", "heal", -4.5)
			BillboardVFX.spawn(get_parent(), "spell_defense_up", global_position + Vector3(0.0, 1.25, 0.0), 1.35)
			BillboardVFX.spawn(get_parent(), "sanctuary_ring", global_position + Vector3(0.0, 1.05, 0.0), 1.45)
			if _aegis_aura_vfx != null and is_instance_valid(_aegis_aura_vfx):
				_aegis_aura_vfx.queue_free()
			BillboardVFX.spawn(get_parent(), "power_chords", global_position + Vector3(0.0, 1.15, 0.0), 1.25)
			_aegis_aura_vfx = BillboardVFX.spawn(self, "aegis_aura", global_position + Vector3(0.0, 1.10, 0.0), 1.0, AEGIS_DURATION)
			if _aegis_aura_vfx != null:
				_aegis_aura_vfx.position = Vector3(0.0, 1.10, 0.0)
			DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.10, 0.0), "AEGIS BLESSING!", "parry")
			gm.call("notify", "Aegis Blessing (20s): Shield, HP Regen, +35% ATK & Wide Parry!")

	_emit_attuned_skills_state()
	gm.emit_signal("tutorial_event", "skill_cast")


func _try_use_potion() -> void:
	if _is_dodging or _attack_lock_timer > 0.08:
		return
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	var prev_hp: float = float(gm.get("hp"))
	if bool(gm.call("use_health_potion")):
		var gained: int = int(round(float(gm.get("hp")) - prev_hp))
		# Souls-like Estus commitment: deliberate 0.68s swig window!
		_is_blocking = false
		_attack_lunge_vel = Vector3.ZERO
		hero_rig.play_action("Consume", 0.08, 0.96)
		_attack_lock_timer = 0.68
		if am != null:
			am.call("play_sfx", "heal", -3.0)
		BillboardVFX.spawn(get_parent(), "heal_aura", global_position + Vector3(0.0, 1.1, 0.0), 1.25)
		DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 2.0, 0.0), "+%d HP" % gained, "heal")
		gm.emit_signal("tutorial_event", "flask_or_rest")
	else:
		if am != null:
			am.call("play_ui", "error", -7.0)


func _try_swap_weapon() -> void:
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	var w: Dictionary = gm.call("cycle_weapon") as Dictionary
	var unlocked: Array = gm.get("unlocked_weapons") as Array
	if unlocked.size() <= 1:
		gm.call("notify", "Open Loot Chests to collect more weapons! (%s)" % str(w.get("name", "")))
		return
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)
	var idx: int = unlocked.find(str(w.get("id", ""))) + 1
	gm.call("notify", "Equipped: %s [%d/%d]" % [str(w.get("name", "Weapon")), idx, unlocked.size()])
	if am != null:
		am.call("play_ui", "select", -6.0)
		am.call("play_sfx", "dodge", -9.0)


func _try_swap_offhand() -> void:
	var gm: Node = _gm()
	var am: Node = _am()
	if gm == null:
		return
	var unlocked: Array = gm.get("unlocked_offhands") as Array
	if unlocked.is_empty():
		gm.call("notify", "No shields or offhands collected yet!")
		return
	var new_id: String = str(gm.call("cycle_offhand"))
	var sc: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
	var label: String = "None (Two-Handed)" if new_id.is_empty() else str((sc.get(new_id, {}) as Dictionary).get("name", new_id))
	gm.call("notify", "Off-Hand: %s" % label)
	if am != null:
		am.call("play_ui", "select", -6.0)


func _try_interact() -> void:
	if _nearby_interactable == null or not is_instance_valid(_nearby_interactable):
		return
	if _nearby_interactable.has_method("interact"):
		hero_rig.play_action("Chest_Open", 0.08, 1.2)
		_attack_lock_timer = 0.45
		_nearby_interactable.call("interact", self)
		_scan_nearby_interactables()


func _execute_attack_payload(payload: Dictionary) -> void:
	if payload.is_empty():
		return
	var mode: String = str(payload.get("mode", "melee"))
	var dmg: int = int(round(float(int(payload.get("damage", 20))) * _get_attack_buff_mult()))
	var world_node: Node = get_parent()

	if mode == "projectile":
		var pkind: String = str(payload.get("proj_kind", "arrow_a"))
		var origin: Vector3 = hero_rig.get_left_hand_world_pos() if pkind.begins_with("arrow") else hero_rig.get_right_hand_world_pos()
		origin += _get_attack_forward() * 0.45 + Vector3(0.0, 0.12, 0.0)
		var dir: Vector3 = _get_3d_aim_direction(origin)
		CombatProjectile.launch(world_node, pkind, origin, dir, dmg, self)
		return

	if mode == "star_twin":
		var origin: Vector3 = hero_rig.get_right_hand_world_pos() + _get_attack_forward() * 0.45 + Vector3(0.0, 0.14, 0.0)
		var base_dir: Vector3 = _get_3d_aim_direction(origin)
		for ang_deg in [-2.4, 2.4]:
			var sdir: Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			CombatProjectile.launch(world_node, "star_bolt", origin, sdir, dmg, self)
		add_camera_shake(0.05)
		return

	if mode == "magma_wave":
		var origin: Vector3 = hero_rig.get_right_hand_world_pos() + _get_attack_forward() * 0.45 + Vector3(0.0, 0.14, 0.0)
		var base_dir: Vector3 = _get_3d_aim_direction(origin)
		base_dir = (base_dir + Vector3(0.0, 0.14, 0.0)).normalized()
		for ang_deg in [-11.0, 0.0, 11.0]:
			var sdir: Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			CombatProjectile.launch(world_node, "magma_orb", origin, sdir, dmg, self)
		add_camera_shake(0.12)
		return

	if mode == "briar_eruption":
		var target_pos: Vector3 = _find_spell_target_pos(16.0, 8.0)
		BillboardVFX.spawn(world_node, "nature_tentacles", target_pos + Vector3(0.0, 0.85, 0.0), 1.45)
		BillboardVFX.spawn(world_node, "worm_poison", target_pos + Vector3(0.0, 0.65, 0.0), 1.15)
		BillboardVFX.spawn(world_node, "nature_burst", target_pos + Vector3(0.0, 0.55, 0.0), 1.55)
		var am_n: Node = _am()
		if am_n != null:
			am_n.call("play_ground_slam", "fist")
			am_n.call("play_sfx", "heal", -6.0)
		add_camera_shake(0.16)
		_damage_targets_in_sphere(target_pos + Vector3(0.0, 0.9, 0.0), 4.4, dmg, "nature", true, -1.0)
		# Wildwood Lifedrain restores +14 HP to the caster!
		var gm_n: Node = _gm()
		if gm_n != null:
			var cur_hp: float = float(gm_n.get("hp"))
			var max_h: float = float(gm_n.get("max_hp"))
			if cur_hp < max_h - 0.5:
				var healed: float = minf(14.0, max_h - cur_hp)
				gm_n.set("hp", cur_hp + healed)
				gm_n.emit_signal("stats_changed")
				BillboardVFX.spawn(world_node, "heal_aura", global_position + Vector3(0.0, 1.0, 0.0), 0.9)
				DamageNumber.spawn(world_node, global_position + Vector3(0.0, 2.0, 0.0), "+%d HP" % int(round(healed)), "heal")
		return

	if mode == "starfall":
		var target_pos: Vector3 = _find_spell_target_pos(18.0, 9.0)
		BillboardVFX.spawn(world_node, "star_constellation", target_pos + Vector3(0.0, 2.2, 0.0), 1.4)
		var offsets: Array[Vector3] = [
			Vector3(-1.5, 0.0, -0.8),
			Vector3(0.0, 0.0, 0.2),
			Vector3(1.5, 0.0, -0.6),
		]
		for k in offsets.size():
			var land_pt: Vector3 = target_pos + offsets[k]
			var sky_pt: Vector3 = land_pt + Vector3(float(k - 1) * 1.4, 11.5 + float(k) * 2.2, -2.5)
			var fall_dir: Vector3 = (land_pt - sky_pt).normalized()
			CombatProjectile.launch(world_node, "star_meteor", sky_pt, fall_dir, dmg, self)
		add_camera_shake(0.15)
		return

	if mode == "void_vortex":
		var target_pos: Vector3 = _find_spell_target_pos(16.0, 8.0)
		BillboardVFX.spawn(world_node, "void_absorb", target_pos + Vector3(0.0, 1.0, 0.0), 1.65)
		BillboardVFX.spawn(world_node, "arcane_burst", target_pos + Vector3(0.0, 0.9, 0.0), 1.75)
		BillboardVFX.spawn(world_node, "anima_surge", target_pos + Vector3(0.0, 1.2, 0.0), 1.35)
		var am_v: Node = _am()
		if am_v != null:
			am_v.call("play_sfx", "spell_cast", -1.5)
			am_v.call("play_ground_slam", "hammer")
		add_camera_shake(0.24)
		var v_hits: int = _damage_targets_in_sphere(target_pos + Vector3(0.0, 0.9, 0.0), 5.5, dmg, "arcane", true, -1.0)
		# Siphon Mana back into the Grimoire (+25 MP if enemies struck, +10 MP ambient resonance)!
		var gm_v: Node = _gm()
		if gm_v != null:
			var gain_mp: float = 25.0 if v_hits > 0 else 10.0
			var cur_mn: float = float(gm_v.get("mana"))
			var max_mn: float = float(gm_v.get("max_mana"))
			gm_v.set("mana", minf(max_mn, cur_mn + gain_mp))
			gm_v.emit_signal("stats_changed")
			DamageNumber.spawn(world_node, global_position + Vector3(0.0, 2.05, 0.0), "+%d MP" % int(gain_mp), "mana")
		return

	if mode == "volley":
		var origin: Vector3 = hero_rig.get_left_hand_world_pos() + _get_attack_forward() * 0.45 + Vector3(0.0, 0.12, 0.0)
		var base_dir: Vector3 = _get_3d_aim_direction(origin)
		for ang_deg in [-7.5, 0.0, 7.5]:
			var spread_dir: Vector3 = base_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			CombatProjectile.launch(world_node, "arrow_b", origin, spread_dir, dmg, self)
		add_camera_shake(0.10)
		return

	if mode == "lightning":
		var strike_pos: Vector3 = _find_lightning_target_pos()
		BillboardVFX.spawn(world_node, "lightning_strike", strike_pos + Vector3(0.0, 1.8, 0.0), 1.45)
		BillboardVFX.spawn(world_node, "heavy_hit", strike_pos + Vector3(0.0, 0.5, 0.0), 1.15)
		var am: Node = _am()
		if am != null:
			am.call("play_sfx", "electric_hit", -2.0)
		add_camera_shake(0.22)
		_damage_targets_in_sphere(strike_pos + Vector3(0.0, 0.9, 0.0), 4.8, dmg, "lightning", true, -1.0)
		return

	# Melee / Heavy / Ground-Slam / Shield Bash sweep (boosted into 2x RIPOSTE after a Perfect Parry!)
	var reach: float = float(payload.get("range", 2.6))
	var arc_cos: float = float(payload.get("arc_cos", 0.25))
	var is_heavy: bool = bool(payload.get("is_heavy", false))
	var is_slam: bool = bool(payload.get("ground_slam", false))
	var crit_c: float = float(payload.get("crit_chance", 0.15))
	var custom_kind: String = str(payload.get("dmg_kind", ""))
	var extra_vfx: String = str(payload.get("extra_vfx", ""))
	var is_riposte: bool = _riposte_timer > 0.0
	var is_crit: bool = is_riposte or (randf() < crit_c)
	var final_dmg: int = int(round(float(dmg) * (2.0 if is_riposte else (1.45 if is_crit else 1.0))))
	var atk_fwd: Vector3 = _get_attack_forward()
	var hit_center: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + atk_fwd * (reach * 0.48)

	# Heavy ground-slam shockwave burst + layered earth-impact boom even on empty ground!
	if is_slam:
		var slam_pos: Vector3 = global_position + atk_fwd * 1.85 + Vector3(0.0, 0.35, 0.0)
		BillboardVFX.spawn(world_node, "heavy_hit", slam_pos, 1.40)
		if custom_kind == "breaker":
			BillboardVFX.spawn(world_node, "sanctuary_ring", slam_pos + Vector3(0.0, 0.15, 0.0), 1.45)
			BillboardVFX.spawn(world_node, "kaboom", slam_pos + Vector3(0.0, 0.55, 0.0), 1.20)
		add_camera_shake(0.24 if custom_kind == "breaker" else 0.18)
		var am_slam: Node = _am()
		if am_slam != null:
			am_slam.call("play_ground_slam", str(payload.get("archetype", "heavy")))
	if not extra_vfx.is_empty():
		var vfx_pos: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + (atk_fwd * 1.4 if extra_vfx != "wheel_slash" else Vector3.ZERO)
		BillboardVFX.spawn(world_node, extra_vfx, vfx_pos, 1.35)

	var out_dmg_kind: String = custom_kind if not custom_kind.is_empty() else ("crit" if is_crit else "normal")
	var hit_count: int = _damage_targets_in_sphere(
		hit_center,
		reach * (0.92 if is_riposte else 0.78),
		final_dmg,
		out_dmg_kind,
		is_heavy or is_crit,
		arc_cos
	)
	if hit_count > 0:
		# Souls combat resource loop: melee strikes actively siphon Mana back (+6 light / +10 heavy)!
		var gm_mp: Node = _gm()
		if gm_mp != null:
			var mp_gain: float = 10.0 if (is_heavy or is_crit) else 6.0
			var mn_cur: float = float(gm_mp.get("mana"))
			var mn_max: float = float(gm_mp.get("max_mana"))
			if mn_cur < mn_max:
				gm_mp.set("mana", minf(mn_max, mn_cur + mp_gain))
				gm_mp.emit_signal("stats_changed")
		if is_riposte:
			_riposte_timer = 0.0
			parry_state_updated.emit(_parry_cd_timer, _parry_window_timer > 0.0, false)
			DamageNumber.spawn(world_node, global_position + Vector3(0.0, 2.05, 0.0), "RIPOSTE!", "parry")
		var am_h: Node = _am()
		if am_h != null:
			am_h.call("play_sfx", "crit_impact" if (is_crit or is_heavy) else "hit_impact", -2.0 if is_riposte else -3.0)
		trigger_hitstop(0.068 if is_riposte else (0.052 if (is_heavy or is_crit) else 0.032))
		add_camera_shake(0.22 if is_riposte else (0.16 if (is_heavy or is_crit) else 0.07))


func _damage_targets_in_sphere(
	center: Vector3,
	radius: float,
	damage: int,
	dmg_kind: String,
	is_heavy: bool,
	min_arc_cos: float
) -> int:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sh
	params.transform = Transform3D(Basis.IDENTITY, center)
	params.collision_mask = 4 # Layer 3 ("Enemy" / Training Dummy)
	var hits: Array[Dictionary] = space.intersect_shape(params, 16)

	var fwd: Vector3 = _get_attack_forward()
	var damaged: Array[Node] = []
	for res in hits:
		var col: Object = res.get("collider", null)
		var tgt: Node = _find_damageable(col)
		if tgt == null or tgt == self or damaged.has(tgt):
			continue
		if min_arc_cos > -0.9 and tgt is Node3D:
			var tpos: Vector3 = (tgt as Node3D).global_position
			var to_t := Vector3(tpos.x - global_position.x, 0.0, tpos.z - global_position.z)
			if to_t.length() > 0.65 and to_t.normalized().dot(fwd) < min_arc_cos:
				continue
		damaged.append(tgt)
		var push: Vector3 = fwd
		var hit_vfx_pos: Vector3 = center
		if tgt is Node3D:
			var tp: Vector3 = (tgt as Node3D).global_position
			push = (tp - global_position).normalized()
			hit_vfx_pos = tp + Vector3(0.0, 1.15, 0.0)
		tgt.call("take_damage", damage, push, dmg_kind, is_heavy)
		if dmg_kind == "normal" or dmg_kind == "crit":
			BillboardVFX.spawn(get_parent(), "heavy_hit" if is_heavy else "slash_hit", hit_vfx_pos, 1.15 if is_heavy else 0.9)
			if dmg_kind == "crit":
				BillboardVFX.spawn(get_parent(), "blood_impact", hit_vfx_pos, 1.25)
	return damaged.size()


func _find_lightning_target_pos() -> Vector3:
	return _find_spell_target_pos(16.0, 7.0)


func _find_spell_target_pos(max_lock_dist: float = 16.0, fallback_dist: float = 8.0) -> Vector3:
	if _locked_target != null and is_instance_valid(_locked_target) and global_position.distance_to(_locked_target.global_position) <= max_lock_dist + 4.0:
		return _locked_target.global_position
	# Target nearest alive enemy/dummy in front of the character's facing direction, or ground ahead!
	var fwd: Vector3 = _get_attack_forward()
	var best_pos: Vector3 = global_position + fwd * fallback_dist
	if terrain_ref != null:
		best_pos.y = maxf(best_pos.y, terrain_ref.get_height(best_pos.x, best_pos.z))

	var best_dist: float = max_lock_dist
	for n in get_tree().get_nodes_in_group("damageable"):
		if n is Node3D and is_instance_valid(n):
			if n.has_method("is_alive") and not bool(n.call("is_alive")):
				continue
			var np: Vector3 = (n as Node3D).global_position
			var delta_v: Vector3 = np - global_position
			var d: float = delta_v.length()
			if d < best_dist and Vector3(delta_v.x, 0.0, delta_v.z).normalized().dot(fwd) > 0.35:
				best_dist = d
				best_pos = np
	return best_pos


## Souls-like facing resolution: Locked Target -> Active Movement Stick/WASD -> Current Character Facing!
func _resolve_attack_yaw() -> float:
	if _locked_target != null and is_instance_valid(_locked_target):
		var to_t: Vector3 = _locked_target.global_position - global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.01:
			return atan2(-to_t.x, -to_t.z)
	var move_dir: Vector3 = _get_move_direction()
	if move_dir.length() > 0.12:
		return atan2(-move_dir.x, -move_dir.z)
	return get_facing_yaw()


func _get_attack_forward() -> Vector3:
	return Vector3(-sin(_attack_target_yaw), 0.0, -cos(_attack_target_yaw)).normalized()


func _get_facing_forward() -> Vector3:
	var fy: float = get_facing_yaw()
	return Vector3(-sin(fy), 0.0, -cos(fy)).normalized()


func _get_flat_aim_forward() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw)).normalized()


func _get_3d_aim_direction(from_pos: Vector3) -> Vector3:
	if _locked_target != null and is_instance_valid(_locked_target):
		var lock_pt: Vector3 = _locked_target.call("get_lock_point") as Vector3 if _locked_target.has_method("get_lock_point") else (_locked_target.global_position + Vector3(0.0, 1.05, 0.0))
		return (lock_pt - from_pos).normalized()
	# Shoot along the character's attack facing direction, with subtle vertical assist onto aligned targets!
	var fwd: Vector3 = _get_attack_forward()
	var best_pt := Vector3.ZERO
	var best_score: float = 9999.0
	for n in get_tree().get_nodes_in_group("damageable"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var n3: Node3D = n as Node3D
		var delta_flat := Vector3(n3.global_position.x - global_position.x, 0.0, n3.global_position.z - global_position.z)
		var dist: float = delta_flat.length()
		if dist < 1.2 or dist > 34.0:
			continue
		var align: float = delta_flat.normalized().dot(fwd)
		if align < 0.86:
			continue
		var score: float = dist * (1.5 - align)
		if score < best_score:
			best_score = score
			best_pt = n3.call("get_lock_point") as Vector3 if n3.has_method("get_lock_point") else (n3.global_position + Vector3(0.0, 1.05, 0.0))
	if best_score < 9000.0:
		return (best_pt - from_pos).normalized()
	return fwd


## Dedicated Active Parry deflect ([B] key) — cancels late attack recovery for crisp Sekiro-style parries!
func _try_active_parry() -> void:
	if _is_dodging or _is_dead or not is_on_floor() or _parry_cd_timer > 0.0:
		return
	if _attack_lock_timer > 0.28:
		return
	if hero_rig.is_weapons_sheathed():
		hero_rig.set_weapons_sheathed(false)
	_attack_lock_timer = 0.24
	_pending_hit_timer = -1.0
	_pending_hit_2_timer = -1.0
	_pending_attack = {}
	_pending_attack_2 = {}
	_buffered_action = ""
	_attack_lunge_vel = Vector3.ZERO
	_attack_target_yaw = _resolve_attack_yaw()
	_parry_window_timer = _get_effective_parry_window()
	_parry_cd_timer = PARRY_COOLDOWN
	parry_state_updated.emit(_parry_cd_timer, true, _riposte_timer > 0.0)

	hero_rig.play_action("Parry_Deflect", 0.05, 1.45)
	var spark_pt: Vector3 = hero_rig.get_left_hand_world_pos() if hero_rig.has_shield_equipped() else hero_rig.get_right_hand_world_pos()
	BillboardVFX.spawn(get_parent(), "parry_spark", spark_pt, 0.58)
	var am: Node = _am()
	if am != null:
		am.call("play_sfx_pitched", "block", -6.5, 1.32, 0.05)


func _toggle_lock_on() -> void:
	if _locked_target != null:
		_clear_lock_on()
		return
	var best: Node3D = null
	var best_score: float = 9999.0
	var fwd: Vector3 = _get_flat_aim_forward()
	for n in get_tree().get_nodes_in_group("enemies"):
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var n3: Node3D = n as Node3D
		var delta_v: Vector3 = n3.global_position - global_position
		var dist: float = delta_v.length()
		if dist > 26.0 or dist < 0.3:
			continue
		var dot_f: float = Vector3(delta_v.x, 0.0, delta_v.z).normalized().dot(fwd)
		if dot_f < 0.20:
			continue
		var score: float = dist * (1.65 - dot_f)
		if score < best_score:
			best_score = score
			best = n3
	if best != null:
		_locked_target = best
		if best.has_method("set_locked_on"):
			best.call("set_locked_on", true)
		var am: Node = _am()
		if am != null:
			am.call("play_ui", "select", -7.0)


func _clear_lock_on() -> void:
	if _locked_target != null and is_instance_valid(_locked_target) and _locked_target.has_method("set_locked_on"):
		_locked_target.call("set_locked_on", false)
	_locked_target = null


func _spend_stamina(cost: float) -> bool:
	var gm: Node = _gm()
	if gm == null:
		return true
	if _stamina_exhausted:
		return false
	var st: float = float(gm.get("stamina"))
	if st < 2.0:
		_set_stamina_exhausted(true)
		return false
	var next_st: float = maxf(0.0, st - cost)
	gm.set("stamina", next_st)
	gm.emit_signal("stats_changed")
	_stamina_regen_delay = 0.82
	if next_st <= 0.1:
		_set_stamina_exhausted(true)
	return true


func _scan_nearby_interactables() -> void:
	var best: Node = null
	var best_d_sq: float = 10.24 # 3.2m squared (zero sqrt across 85+ world interactables!)
	for node in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var d_sq: float = global_position.distance_squared_to((node as Node3D).global_position)
		if d_sq < best_d_sq:
			if node.has_method("can_interact") and not bool(node.call("can_interact")):
				continue
			best_d_sq = d_sq
			best = node

	_nearby_interactable = best
	var next_prompt: String = ""
	if best != null and best.has_method("get_interact_prompt"):
		var raw_p: String = str(best.call("get_interact_prompt"))
		# Strip legacy "[E] " prefix if present and apply adaptive [Y] (Xbox) or [E] (KB) glyph!
		if raw_p.begins_with("[E] "):
			raw_p = raw_p.substr(4)
		next_prompt = ("[Y] " if _using_gamepad else "[E] ") + raw_p
	if next_prompt != _last_interact_prompt:
		_last_interact_prompt = next_prompt
		var gm: Node = _gm()
		if gm != null:
			gm.call("set_interact_prompt", next_prompt)


func _find_damageable(obj: Object) -> Node:
	if obj == null or not (obj is Node):
		return null
	var cur: Node = obj as Node
	while cur != null:
		if cur.has_method("take_damage"):
			return cur
		cur = cur.get_parent()
	return null


func _set_stamina_exhausted(val: bool) -> void:
	if _stamina_exhausted == val:
		return
	_stamina_exhausted = val
	stamina_exhausted_changed.emit(val)


func _get_move_direction() -> Vector3:
	var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		var stick := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X), Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y))
		if stick.length() > 0.16:
			_set_using_gamepad(true)
			var norm_l: float = clampf((stick.length() - 0.16) / 0.84, 0.0, 1.0)
			if norm_l > iv.length():
				iv = stick.normalized() * norm_l
	var mag: float = clampf(iv.length(), 0.0, 1.0)
	_move_analog_mag = mag
	if mag < 0.06:
		return Vector3.ZERO
	var cam_basis := Basis(Vector3.UP, _yaw)
	return (cam_basis * Vector3(iv.x, 0.0, iv.y)).normalized()


func _start_dodge() -> void:
	_is_dodging = true
	_dodge_timer = 0.42
	var dir: Vector3 = _get_move_direction()
	if dir.length() > 0.1:
		_dodge_dir = dir
		rig_pivot.rotation.y = atan2(-dir.x, -dir.z)
	else:
		_dodge_dir = -rig_pivot.global_transform.basis.z.normalized()
	hero_rig.play_action("Roll", 0.06, 1.2)
	var am: Node = _am()
	if am != null:
		am.call("play_sfx", "dodge", -6.0)


func _on_footstep_planted(is_left: bool, intensity: float) -> void:
	if _is_paused or _is_map_open or _is_loadout_open or not is_on_floor():
		return
	var am: Node = _am()
	if am == null:
		return
	var on_stone: bool = Vector2(global_position.x, global_position.z).length() < 12.0
	if not on_stone and terrain_ref != null:
		on_stone = terrain_ref.get_trail_mask(global_position.x, global_position.z, 3.0) > 0.45
	am.call("play_footstep", on_stone, intensity, is_left)
