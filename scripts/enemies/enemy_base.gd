class_name EnemyBase
extends CharacterBody3D
## Smart ARPG Enemy & Multi-Phase Biome Boss Controller.
## Supports all 6 regular Bestiary roles + 3 Biome Bosses with:
## - Distance sleep culling (>92m) & Outpost Safe-Haven leash (36m)
## - Readable 3D ground danger telegraph rings before heavy/boss slams
## - Universal Guard / Break Bar heavily depleted by Perfect Parries & Heavy hits (1.5x DMG when Broken!)
## - Unique per-enemy Break pools, recovery windows, and multi-hit combat combos
## - Smooth terrain-following chase, obstacle steering, lateral combat strafing
## - Compact world-space floating HP + Break bars, Lock-On reticle, Hit Flash, & 3D Loot Drops.

signal enemy_died(enemy: EnemyBase)

const SLEEP_DISTANCE := 92.0
const OUTPOST_SAFE_RADIUS := 36.0
const LEASH_DISTANCE := 48.0

const ARCHETYPES: Dictionary = {
	"forest_imp": {
		"name": "Forest Imp", "title": "", "level": 1, "is_boss": false,
		"species": "imp", "tex_var": 2, "scale": 0.94,
		"hp": 210.0, "damage": 24, "speed": 5.9, "xp": 38, "gold": 14,
		"aggro_range": 19.0, "attack_range": 2.45, "preferred_range": 1.9, "is_ranged": false,
		"break_max": 70.0, "parry_break": 70.0, "break_recovery": 2.4, "combo_max": 2, "attack_cd": 0.95,
		"weapon": "res://assets/models/weapons/dagger_A.gltf", "w_kind": "dagger",
		"offhand": "", "o_kind": "",
		"emissive": Color(0.55, 1.0, 0.35), "emissive_e": 1.5,
		"role": "skirmisher",
	},
	"puglin_scout": {
		"name": "Puglin Scout", "title": "", "level": 1, "is_boss": false,
		"species": "puglin", "tex_var": 1, "scale": 1.10,
		"hp": 260.0, "damage": 26, "speed": 5.2, "xp": 42, "gold": 16,
		"aggro_range": 19.0, "attack_range": 2.35, "preferred_range": 1.85, "is_ranged": false,
		"break_max": 110.0, "parry_break": 78.0, "break_recovery": 3.0, "combo_max": 2, "attack_cd": 1.05,
		"weapon": "res://assets/models/weapons/sword_A.gltf", "w_kind": "melee",
		"offhand": "res://assets/models/props/Shield_Wooden.gltf", "o_kind": "shield_wood",
		"emissive": Color(0.95, 0.85, 0.32), "emissive_e": 1.4,
		"role": "scout",
	},
	"puglin_marksman": {
		"name": "Puglin Marksman", "title": "", "level": 2, "is_boss": false,
		"species": "puglin", "tex_var": 2, "scale": 1.10,
		"hp": 190.0, "damage": 28, "speed": 5.0, "xp": 48, "gold": 18,
		"aggro_range": 24.0, "attack_range": 18.0, "preferred_range": 12.0, "is_ranged": true,
		"break_max": 60.0, "parry_break": 60.0, "break_recovery": 2.6, "combo_max": 1, "attack_cd": 1.40,
		"weapon": "res://assets/models/weapons/bow_A_withString.gltf", "w_kind": "bow",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.56, 0.25), "emissive_e": 1.5,
		"role": "archer",
	},
	"puglin_brute": {
		"name": "Puglin Brute", "title": "", "level": 3, "is_boss": false,
		"species": "puglin", "tex_var": 3, "scale": 1.42,
		"hp": 480.0, "damage": 42, "speed": 4.35, "xp": 82, "gold": 32,
		"aggro_range": 20.0, "attack_range": 3.10, "preferred_range": 2.4, "is_ranged": false,
		"break_max": 180.0, "parry_break": 95.0, "break_recovery": 3.9, "combo_max": 2, "attack_cd": 1.35,
		"weapon": "res://assets/models/weapons/hammer_B.gltf", "w_kind": "heavy",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.62, 0.22), "emissive_e": 1.7,
		"role": "brute",
	},
	"ember_imp": {
		"name": "Ember Imp", "title": "", "level": 3, "is_boss": false,
		"species": "imp", "tex_var": 1, "scale": 0.98,
		"hp": 270.0, "damage": 34, "speed": 5.2, "xp": 72, "gold": 26,
		"aggro_range": 23.0, "attack_range": 17.0, "preferred_range": 11.0, "is_ranged": true,
		"break_max": 85.0, "parry_break": 75.0, "break_recovery": 2.2, "combo_max": 1, "attack_cd": 1.45,
		"weapon": "res://assets/models/weapons/wand_A.gltf", "w_kind": "magic",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.42, 0.12), "emissive_e": 2.4,
		"role": "pyro",
	},
	"astral_imp": {
		"name": "Astral Imp", "title": "", "level": 4, "is_boss": false,
		"species": "imp", "tex_var": 3, "scale": 1.02,
		"hp": 330.0, "damage": 38, "speed": 5.5, "xp": 92, "gold": 34,
		"aggro_range": 24.0, "attack_range": 18.0, "preferred_range": 11.5, "is_ranged": true,
		"break_max": 95.0, "parry_break": 78.0, "break_recovery": 2.0, "combo_max": 1, "attack_cd": 1.30,
		"weapon": "res://assets/models/weapons/staff_B.gltf", "w_kind": "magic",
		"offhand": "", "o_kind": "",
		"emissive": Color(0.54, 0.88, 1.0), "emissive_e": 2.5,
		"role": "astral",
	},
	"boss_thornhide": {
		"name": "Thornhide", "title": "Puglin Warlord of the Arch", "level": 4, "is_boss": true,
		"boss_id": "boss_thornhide", "species": "puglin", "tex_var": 1, "scale": 1.80,
		"hp": 1650.0, "damage": 48, "speed": 5.1, "xp": 320, "gold": 150,
		"aggro_range": 26.0, "attack_range": 3.70, "preferred_range": 2.8, "is_ranged": false,
		"break_max": 280.0, "parry_break": 105.0, "break_recovery": 4.4, "combo_max": 3, "attack_cd": 1.15,
		"weapon": "res://assets/models/weapons/axe_C.gltf", "w_kind": "heavy",
		"offhand": "res://assets/models/weapons/shield_C.gltf", "o_kind": "shield",
		"emissive": Color(0.62, 1.0, 0.30), "emissive_e": 2.2,
		"role": "boss_warlord",
		"reward_weapon": "axe_c", "reward_offhand": "shield_c",
	},
	"boss_skarok": {
		"name": "Skarok", "title": "Badlands Ironcrusher", "level": 5, "is_boss": true,
		"boss_id": "boss_skarok", "species": "puglin", "tex_var": 3, "scale": 1.90,
		"hp": 2150.0, "damage": 58, "speed": 4.7, "xp": 420, "gold": 200,
		"aggro_range": 28.0, "attack_range": 4.00, "preferred_range": 3.0, "is_ranged": false,
		"break_max": 360.0, "parry_break": 115.0, "break_recovery": 5.0, "combo_max": 3, "attack_cd": 1.25,
		"weapon": "res://assets/models/weapons/hammer_C.gltf", "w_kind": "heavy",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.66, 0.18), "emissive_e": 2.4,
		"role": "boss_crusher",
		"reward_weapon": "hammer_c", "reward_offhand": "",
	},
	"boss_malakor": {
		"name": "Malakor", "title": "Cinderlord of the Grove", "level": 6, "is_boss": true,
		"boss_id": "boss_malakor", "species": "imp", "tex_var": 1, "scale": 1.88,
		"hp": 2450.0, "damage": 60, "speed": 5.6, "xp": 560, "gold": 300,
		"aggro_range": 30.0, "attack_range": 19.0, "preferred_range": 10.0, "is_ranged": true,
		"break_max": 270.0, "parry_break": 100.0, "break_recovery": 3.4, "combo_max": 2, "attack_cd": 1.15,
		"weapon": "res://assets/models/weapons/staff_B.gltf", "w_kind": "magic",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.36, 0.10), "emissive_e": 3.2,
		"role": "boss_cinderlord",
		"reward_weapon": "sword_e", "reward_offhand": "grimoire_b",
	},
}

enum State { IDLE, PATROL, CHASE, STRAFE, TELEGRAPH, ATTACK, STAGGER, RETURN, DEAD }

var archetype_id: String = "puglin_scout"
var camp_origin := Vector3.ZERO
var terrain_ref: StylizedTerrain = null
var is_boss: bool = false
var boss_id: String = ""
var display_name: String = "Enemy"
var display_title: String = ""
var enemy_level: int = 1
var is_summoned_minion: bool = false
var ignore_outpost_safe_zone: bool = false

var _cfg: Dictionary = {}
var _rig: EnemyRig = null
var _rig_pivot: Node3D = null
var _col_shape: CollisionShape3D = null
var _hp_bar_root: Node3D = null
var _hp_fill_mesh: MeshInstance3D = null
var _break_fill_mesh: MeshInstance3D = null
var _break_fill_mat: StandardMaterial3D = null
var _hp_name_lbl: Label3D = null
var _lock_reticle: MeshInstance3D = null
var _telegraph_ring: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null

var _state: State = State.IDLE
var _max_hp: float = 100.0
var _hp: float = 100.0
var _break_max: float = 80.0
var _break_val: float = 80.0
var _parry_break_dmg: float = 70.0
var _break_recovery_dur: float = 3.0
var _break_recovery_timer: float = 0.0
var _is_broken: bool = false
var _break_regen_delay: float = 0.0
var _combo_remaining: int = 0
var _phase: int = 1
var _boss_hud_active: bool = false
var _summoned_phase_2: bool = false

var _patrol_target := Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cd_timer: float = 0.0
var _strafe_dir: float = 1.0
var _hit_flash_timer: float = 0.0
var _knockback_vel := Vector3.ZERO
var _death_timer: float = 0.0
var _is_sleeping: bool = false
var _sleep_check_timer: float = 0.45

# Active telegraphed move parameters
var _active_move: String = "melee_light"
var _telegraph_duration: float = 0.5
var _telegraph_elapsed: float = 0.0
var _telegraph_radius: float = 2.6
var _telegraph_pos := Vector3.ZERO
var _attack_hit_fired: bool = false
var _attack_hit_delay: float = 0.25
var _attack_lunge_vel := Vector3.ZERO
var _move_cycle: int = 0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 2.0


func configure(arch_id: String, origin_pos: Vector3, terrain_node: StylizedTerrain, summoned: bool = false) -> void:
	archetype_id = arch_id if ARCHETYPES.has(arch_id) else "puglin_scout"
	camp_origin = origin_pos
	terrain_ref = terrain_node
	is_summoned_minion = summoned
	_cfg = ARCHETYPES[archetype_id] as Dictionary
	is_boss = bool(_cfg.get("is_boss", false))
	boss_id = str(_cfg.get("boss_id", ""))
	display_name = str(_cfg.get("name", "Enemy"))
	display_title = str(_cfg.get("title", ""))
	enemy_level = int(_cfg.get("level", 1))
	_max_hp = float(_cfg.get("hp", 200.0))
	_hp = _max_hp
	_break_max = float(_cfg.get("break_max", 80.0))
	_break_val = _break_max
	_parry_break_dmg = float(_cfg.get("parry_break", 70.0))
	_break_recovery_dur = float(_cfg.get("break_recovery", 3.0))
	_break_recovery_timer = 0.0
	_is_broken = false
	_break_regen_delay = 0.0
	_combo_remaining = 0
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0
	_attack_cd_timer = randf_range(0.18, 0.55)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("damageable")
	if is_boss:
		add_to_group("bosses")

	# Layer 3 ("Enemy" = bit 4); collides with World (1), Player (2), and other Enemies (4)
	collision_layer = 4
	collision_mask = 7
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(52.0)

	if _cfg.is_empty():
		configure(archetype_id, global_position, terrain_ref)

	var sc: float = float(_cfg.get("scale", 1.0))
	var is_imp: bool = str(_cfg.get("species", "puglin")) == "imp"
	var body_h: float = (1.62 if is_imp else 1.02) * sc
	var body_r: float = (0.38 if is_imp else 0.40) * sc

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_r
	cap.height = maxf(body_r * 2.1, body_h)
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(_col_shape)

	_rig_pivot = Node3D.new()
	_rig_pivot.scale = Vector3(sc, sc, sc)
	add_child(_rig_pivot)

	_rig = EnemyRig.new()
	_rig_pivot.add_child(_rig)
	_rig.setup(
		str(_cfg.get("species", "puglin")),
		int(_cfg.get("tex_var", 1)),
		str(_cfg.get("weapon", "")),
		str(_cfg.get("w_kind", "melee")),
		str(_cfg.get("offhand", "")),
		str(_cfg.get("o_kind", "")),
		_cfg.get("emissive", Color(1.0, 0.7, 0.25)) as Color,
		float(_cfg.get("emissive_e", 1.6))
	)

	_build_world_hp_bar(body_h + 0.42)
	_build_lock_reticle(body_h * 0.56, body_r * 1.45)
	_build_telegraph_ring()

	if is_boss and str(_cfg.get("role", "")) == "boss_cinderlord":
		# Fiery ambient boss aura around Malakor!
		var glow := OmniLight3D.new()
		glow.position = Vector3(0.0, body_h * 0.55, 0.0)
		glow.light_color = Color(1.0, 0.42, 0.12)
		glow.light_energy = 2.4
		glow.omni_range = 10.0
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 35.0
		glow.distance_fade_length = 20.0
		add_child(glow)

	_state = State.CHASE if is_summoned_minion else State.IDLE
	_state_timer = randf_range(1.2, 3.4)
	_sleep_check_timer = randf_range(0.0, 0.65)
	_patrol_target = camp_origin


func is_alive() -> bool:
	return _state != State.DEAD and _hp > 0.0


func is_in_combat() -> bool:
	return is_alive() and (_state == State.CHASE or _state == State.STRAFE or _state == State.TELEGRAPH or _state == State.ATTACK or _state == State.STAGGER)


func get_lock_point() -> Vector3:
	if _rig != null:
		return global_position.lerp(_rig.get_head_world_pos(), 0.72)
	return global_position + Vector3(0.0, 1.1, 0.0)


func set_locked_on(locked: bool) -> void:
	if _lock_reticle != null:
		_lock_reticle.visible = locked and is_alive()


func alert_from_pack() -> void:
	if _state == State.IDLE or _state == State.PATROL:
		_enter_chase()


## Called by PlayerController when the player lands a Perfect Parry ([B] or timed [V])!
## Heavily depletes this enemy's Break Bar; triggers full Guard Break (1.5x DMG) when depleted!
func on_parried_by_player() -> void:
	if _state == State.DEAD:
		return
	_hide_telegraph()
	_combo_remaining = 0
	_attack_hit_fired = true
	_attack_lunge_vel = Vector3.ZERO
	_apply_break_damage(_parry_break_dmg, true)


func _apply_break_damage(amount: float, from_parry: bool) -> void:
	if _state == State.DEAD or _is_broken or amount <= 0.0:
		return
	_break_val = maxf(0.0, _break_val - amount)
	_break_regen_delay = 3.6 if is_boss else 4.2
	if _hp_bar_root != null and not is_boss:
		_hp_bar_root.visible = true

	if _break_val <= 0.0:
		_trigger_guard_break()
	elif from_parry:
		# Parry took a huge chunk out of Guard — brief deflect recoil so follow-ups feel crisp!
		_state = State.STAGGER
		_state_timer = 0.44
		if _rig != null:
			_rig.play_action("Hurt", 0.05, 1.1)
		var parent: Node = get_parent()
		BillboardVFX.spawn(parent, "parry_spark", get_lock_point(), 1.15)
		DamageNumber.spawn(parent, get_lock_point() + Vector3(0.0, 0.55, 0.0), "GUARD -%d!" % int(round(amount)), "parry")
		_update_break_visuals()
	else:
		_update_break_visuals()


func _trigger_guard_break() -> void:
	_is_broken = true
	_break_val = 0.0
	_break_recovery_timer = _break_recovery_dur
	_hide_telegraph()
	_combo_remaining = 0
	_attack_hit_fired = true
	_attack_lunge_vel = Vector3.ZERO
	_state = State.STAGGER
	_state_timer = _break_recovery_dur
	if _rig != null:
		_rig.play_action("Stagger", 0.05, 1.0)
	var parent: Node = get_parent()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx_pitched", "crit_impact", -1.5, 0.92, 0.04)
		am.call("play_sfx_pitched", "parry", -2.5, 0.85, 0.04)
	BillboardVFX.spawn(parent, "sanctuary_ring", global_position + Vector3(0.0, 1.0, 0.0), 1.45 if is_boss else 1.05)
	BillboardVFX.spawn(parent, "dummy_stars", get_lock_point() + Vector3(0.0, 0.40, 0.0), 1.35 if is_boss else 1.15)
	DamageNumber.spawn(parent, get_lock_point() + Vector3(0.0, 0.65, 0.0), "GUARD BROKEN!", "parry")
	var gm_b: Node = get_node_or_null("/root/GameManager")
	if gm_b != null:
		gm_b.emit_signal("tutorial_event", "guard_break")
	_update_break_visuals()


func _recover_from_break() -> void:
	_is_broken = false
	_break_recovery_timer = 0.0
	_break_val = _break_max
	_break_regen_delay = 0.0
	if _state == State.STAGGER:
		_state = State.CHASE
		_attack_cd_timer = 0.20
	var parent: Node = get_parent()
	BillboardVFX.spawn(parent, "parry_spark", get_lock_point(), 0.78)
	_update_break_visuals()


func take_damage(amount: int, hit_dir: Vector3 = Vector3.ZERO, dmg_kind: String = "normal", is_heavy: bool = false) -> void:
	if _state == State.DEAD:
		return

	var role: String = str(_cfg.get("role", ""))
	var final_f: float = float(amount)
	var show_kind: String = "parry" if dmg_kind == "reflected" else ("crit" if dmg_kind == "breaker" else dmg_kind)

	# Full 1.5x damage multiplier for the ENTIRE Guard Broken recovery window!
	# While Guard is intact, enemies resist chip damage — rewarding Parries & Heavy Breaks!
	if _is_broken:
		final_f *= 1.5
		show_kind = "crit"
	else:
		var guard_mit: float = 0.76 if (is_boss or role == "brute" or role == "scout") else 0.84
		final_f *= guard_mit

	# Puglin Scout active wooden shield blocks frontal light hits while Guard is intact!
	if not _is_broken and role == "scout" and not is_heavy and dmg_kind != "reflected" and (_state == State.STRAFE or _state == State.CHASE) and randf() < 0.42:
		final_f *= 0.45
		var am_b: Node = get_node_or_null("/root/AudioManager")
		if am_b != null:
			am_b.call("play_sfx", "block", -4.5)
		BillboardVFX.spawn(get_parent(), "parry_spark", _rig.get_left_hand_world_pos(), 0.82)

	var final_dmg: int = maxi(1, int(round(final_f)))
	_hp = maxf(0.0, _hp - float(final_dmg))
	_hit_flash_timer = 0.16
	if _rig != null:
		_rig.set_hit_flash(1.0)

	# Floating Alagard Damage Number!
	var txt: String = "%d!" % final_dmg if (show_kind == "crit" or show_kind == "parry" or is_heavy) else "%d" % final_dmg
	DamageNumber.spawn(get_parent(), get_lock_point() + Vector3(0.0, 0.35, 0.0), txt, show_kind)

	# Aggro immediately + alert nearby camp allies
	if _state == State.IDLE or _state == State.PATROL or _state == State.RETURN:
		_enter_chase()
		_alert_nearby_allies()

	# Knockback (firm hyper-armor while Guard intact; sends them reeling while Broken!)
	var kb_mult: float = (1.25 if _is_broken else (0.25 if is_boss else (0.40 if role == "brute" else 0.65)))
	if hit_dir.length_squared() > 0.01:
		var flat_push := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
		_knockback_vel = flat_push * (7.0 if is_heavy else 3.8) * kb_mult

	# Deplete Break Bar (Reflected shots hit like a full Parry; Breaker slams shatter Guard; Heavy hits chunk strongly!)
	if _hp > 0.0 and not _is_broken:
		if dmg_kind == "reflected":
			_apply_break_damage(_parry_break_dmg * 1.05, true)
		elif dmg_kind == "breaker":
			_apply_break_damage(float(amount) * 1.45, false)
		else:
			var b_mult: float = 0.72 if is_heavy else 0.25
			_apply_break_damage(float(amount) * b_mult, false)

	# Boss Phase 2 Enrage at 55% HP!
	if is_boss and _phase == 1 and _hp > 0.0 and _hp <= _max_hp * 0.55:
		_trigger_boss_phase_2()

	_update_hp_visuals()

	if _hp <= 0.0:
		_die()


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		_process_death(delta)
		return

	var player_node: Node3D = _get_player()

	# Distance sleep culling (>92m) keeps FPS high across all 58 camps & 3 boss arenas (zero sqrt, broadphase-culled)!
	_sleep_check_timer += delta
	if _sleep_check_timer >= 0.65:
		_sleep_check_timer = 0.0
		if player_node != null:
			var dist_sq: float = global_position.distance_squared_to(player_node.global_position)
			var want_sleep: bool = (dist_sq > (SLEEP_DISTANCE * SLEEP_DISTANCE)) and not _boss_hud_active
			if want_sleep != _is_sleeping:
				_is_sleeping = want_sleep
				visible = not _is_sleeping
				if _col_shape != null:
					_col_shape.disabled = _is_sleeping
				if _rig != null:
					_rig.set_animation_paused(_is_sleeping)
	if _is_sleeping:
		return

	# Tick visual feedback timers
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _rig != null:
			_rig.set_hit_flash(_hit_flash_timer / 0.16)
	if _attack_cd_timer > 0.0:
		_attack_cd_timer = maxf(0.0, _attack_cd_timer - delta)

	# Guard / Break Bar Recovery & Natural Regeneration
	if _is_broken:
		_break_recovery_timer -= delta
		if _break_recovery_timer <= 0.0:
			_recover_from_break()
		else:
			_update_break_visuals()
	elif _break_val < _break_max:
		if _break_regen_delay > 0.0:
			_break_regen_delay = maxf(0.0, _break_regen_delay - delta)
		else:
			_break_val = minf(_break_max, _break_val + _break_max * 0.14 * delta)
			_update_break_visuals()
	if _lock_reticle != null and _lock_reticle.visible:
		_lock_reticle.rotation.y += delta * 2.8
	if _hp_bar_root != null and _hp_bar_root.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			_hp_bar_root.global_basis = cam.global_basis

	# Decay knockback smoothly
	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 22.0 * delta)

	# Keep boss HUD bar synced when player enters/leaves Boss Arena
	if is_boss and player_node != null:
		var d_boss: float = global_position.distance_to(player_node.global_position)
		if not _boss_hud_active and d_boss < float(_cfg.get("aggro_range", 24.0)) + 4.0 and _state != State.IDLE:
			_start_boss_hud()
		elif _boss_hud_active and d_boss > 52.0 and _state == State.RETURN:
			_end_boss_hud(false)

	# State Machine
	match _state:
		State.IDLE:
			_process_idle(delta, player_node)
		State.PATROL:
			_process_patrol(delta, player_node)
		State.CHASE:
			_process_chase(delta, player_node)
		State.STRAFE:
			_process_strafe(delta, player_node)
		State.TELEGRAPH:
			_process_telegraph(delta, player_node)
		State.ATTACK:
			_process_attack(delta, player_node)
		State.STAGGER:
			_process_stagger(delta)
		State.RETURN:
			_process_return(delta, player_node)

	# Gravity + safe terrain floor clamp
	if not is_on_floor():
		velocity.y -= _gravity * delta
	velocity.x += _knockback_vel.x
	velocity.z += _knockback_vel.z
	move_and_slide()
	velocity.x -= _knockback_vel.x
	velocity.z -= _knockback_vel.z

	if terrain_ref != null:
		var floor_y: float = terrain_ref.get_height(global_position.x, global_position.z)
		if global_position.y < floor_y - 0.15:
			global_position.y = floor_y + 0.05
			velocity.y = 0.0


func _process_idle(delta: float, player_node: Node3D) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	if _rig != null:
		_rig.travel_idle(0.20)
	if _can_aggro_player(player_node):
		_enter_chase()
		_alert_nearby_allies()
		return
	_state_timer -= delta
	if _state_timer <= 0.0 and not is_boss:
		var ang: float = randf() * TAU
		var rad: float = randf_range(2.5, 7.5)
		_patrol_target = camp_origin + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		_state = State.PATROL
		_state_timer = randf_range(3.5, 6.0)


func _process_patrol(delta: float, player_node: Node3D) -> void:
	if _can_aggro_player(player_node):
		_enter_chase()
		_alert_nearby_allies()
		return
	var to_t := Vector3(_patrol_target.x - global_position.x, 0.0, _patrol_target.z - global_position.z)
	_state_timer -= delta
	if to_t.length() < 1.1 or _state_timer <= 0.0:
		_state = State.IDLE
		_state_timer = randf_range(2.0, 4.5)
		return
	var dir: Vector3 = _steer_around_obstacles(to_t.normalized())
	var spd: float = float(_cfg.get("speed", 4.0)) * 0.42
	velocity.x = move_toward(velocity.x, dir.x * spd, 12.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 12.0 * delta)
	_face_direction(dir, 6.0 * delta)
	if _rig != null:
		_rig.travel("Walk", 0.18)


func _process_chase(delta: float, player_node: Node3D) -> void:
	if _should_leash(player_node):
		_enter_return()
		return
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	var dist: float = to_p.length()
	var atk_r: float = float(_cfg.get("attack_range", 2.5))
	var pref_r: float = float(_cfg.get("preferred_range", 2.0))
	var is_ranged: bool = bool(_cfg.get("is_ranged", false))

	if dist <= atk_r and _attack_cd_timer <= 0.0:
		_begin_telegraph(player_node)
		return

	if dist <= pref_r + 0.65:
		_state = State.STRAFE
		_state_timer = randf_range(0.32, 0.72)
		_strafe_dir = 1.0 if randf() < 0.5 else -1.0
		return

	var dir: Vector3 = _steer_around_obstacles(to_p.normalized())
	var phase_mult: float = 1.24 if _phase >= 2 else 1.0
	var spd: float = float(_cfg.get("speed", 4.8)) * phase_mult
	velocity.x = move_toward(velocity.x, dir.x * spd, 22.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 22.0 * delta)
	_face_direction(dir, 11.5 * delta)
	if _rig != null:
		_rig.travel("Sprint" if (spd >= 4.6 and not is_ranged) else "Jog", 0.14)


func _process_strafe(delta: float, player_node: Node3D) -> void:
	if _should_leash(player_node):
		_enter_return()
		return
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	var dist: float = to_p.length()
	var dir_p: Vector3 = to_p.normalized() if dist > 0.05 else Vector3.FORWARD
	var atk_r: float = float(_cfg.get("attack_range", 2.5))
	var pref_r: float = float(_cfg.get("preferred_range", 2.0))
	var is_ranged: bool = bool(_cfg.get("is_ranged", false))

	if dist > atk_r + 1.4:
		_state = State.CHASE
		return
	if _attack_cd_timer <= 0.0 and dist <= atk_r + 0.4:
		_begin_telegraph(player_node)
		return

	# Ranged enemies back up smoothly if hero rushes too close!
	var move_v: Vector3 = dir_p.cross(Vector3.UP) * _strafe_dir
	if is_ranged and dist < pref_r * 0.65:
		move_v = (-dir_p * 0.85 + move_v * 0.45).normalized()
	elif not is_ranged and dist > pref_r + 0.35:
		move_v = (dir_p * 0.55 + move_v * 0.65).normalized()

	var spd: float = float(_cfg.get("speed", 4.5)) * 0.62
	velocity.x = move_toward(velocity.x, move_v.x * spd, 18.0 * delta)
	velocity.z = move_toward(velocity.z, move_v.z * spd, 18.0 * delta)
	_face_direction(dir_p, 13.0 * delta)
	if _rig != null:
		if str(_cfg.get("role", "")) == "scout" and _attack_cd_timer > 0.25:
			_rig.travel("Block", 0.12)
		else:
			_rig.travel("Walk", 0.14)

	_state_timer -= delta
	if _state_timer <= 0.0:
		_strafe_dir = -_strafe_dir
		_state_timer = randf_range(0.35, 0.78)


func _begin_telegraph(player_node: Node3D) -> void:
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	var dist: float = to_p.length()
	var role: String = str(_cfg.get("role", "scout"))
	var p2: bool = (_phase >= 2)
	var cmax: int = int(_cfg.get("combo_max", 1))
	_move_cycle += 1

	# Roll aggressive multi-hit combos (Phase 2 Bosses chain up to 3-hit parryable strings!)
	_combo_remaining = 0
	if cmax >= 2 and not bool(_cfg.get("is_ranged", false)):
		if is_boss:
			_combo_remaining = (cmax - 1) if p2 else (1 if randf() < 0.75 else 0)
		elif randf() < 0.58:
			_combo_remaining = 1

	# Choose signature attack per role & Boss phase (snappier telegraphs, still crisp & parryable!)
	_active_move = "melee_light"
	_telegraph_duration = 0.26
	_telegraph_radius = 0.0
	_telegraph_pos = player_node.global_position

	if role == "archer":
		_active_move = "ranged_arrow"
		_telegraph_duration = 0.34
	elif role == "pyro":
		_active_move = "ranged_fireball"
		_telegraph_duration = 0.42
	elif role == "astral":
		_active_move = "ranged_astral"
		_telegraph_duration = 0.38
	elif role == "skirmisher":
		_active_move = "claw_lunge" if (_move_cycle % 2 == 0) else "melee_light"
		_telegraph_duration = 0.30 if _active_move == "claw_lunge" else 0.24
	elif role == "brute":
		if _move_cycle % 2 == 0:
			_active_move = "ground_slam"
			_telegraph_duration = 0.56
			_telegraph_radius = 4.2
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 2.7)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.40
	elif role == "boss_warlord":
		var pick: int = _move_cycle % 3
		if pick == 0:
			_active_move = "boss_slam"
			_telegraph_duration = 0.52 if p2 else 0.64
			_telegraph_radius = 5.2 if p2 else 4.5
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.2)
		elif pick == 1:
			_active_move = "shield_charge"
			_telegraph_duration = 0.40 if p2 else 0.46
			_telegraph_radius = 2.6
			_telegraph_pos = player_node.global_position
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.34 if p2 else 0.40
	elif role == "boss_crusher":
		var pick: int = _move_cycle % 3
		if pick == 0 or (p2 and pick == 2):
			_active_move = "boss_quake"
			_telegraph_duration = 0.56 if p2 else 0.68
			_telegraph_radius = 5.8 if p2 else 5.0
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.4)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.38 if p2 else 0.44
	elif role == "boss_cinderlord":
		var pick: int = _move_cycle % 4
		if p2 and pick == 0:
			_active_move = "boss_meteors"
			_telegraph_duration = 0.60
			_telegraph_radius = 5.6
			_telegraph_pos = player_node.global_position
		elif pick == 1:
			_active_move = "boss_lightning"
			_telegraph_duration = 0.54 if p2 else 0.62
			_telegraph_radius = 4.6
			_telegraph_pos = player_node.global_position
		elif pick == 2 and dist < 8.5:
			_active_move = "boss_blink_fire"
			_telegraph_duration = 0.32
			_telegraph_radius = 4.0
			_telegraph_pos = global_position
		else:
			_active_move = "boss_fire_fan"
			_telegraph_duration = 0.40 if p2 else 0.48

	_state = State.TELEGRAPH
	_telegraph_elapsed = 0.0
	if _telegraph_radius > 0.5:
		_show_telegraph(_telegraph_pos, _telegraph_radius)
		var am_t: Node = get_node_or_null("/root/AudioManager")
		if am_t != null:
			am_t.call("play_sfx", "buff_aura", -9.0)
	if _rig != null:
		if _active_move.begins_with("ranged") or _active_move == "boss_meteors" or _active_move == "boss_lightning" or _active_move == "boss_fire_fan":
			_rig.play_action("Spell_Channel" if _active_move != "ranged_arrow" else "Idle_Bow", 0.08, 1.0)
		elif _active_move == "shield_charge":
			_rig.travel("Block", 0.08)
		else:
			_rig.travel_idle(0.08)


func _process_telegraph(delta: float, player_node: Node3D) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
	if player_node != null:
		var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
		if to_p.length_squared() > 0.01:
			_face_direction(to_p.normalized(), 10.0 * delta)
			# Track slightly for targeted spells during first 60% of windup, then lock so player can dodge!
			if (_active_move == "boss_lightning" or _active_move == "boss_meteors") and _telegraph_elapsed < _telegraph_duration * 0.55:
				_telegraph_pos = player_node.global_position
				_show_telegraph(_telegraph_pos, _telegraph_radius)

	_telegraph_elapsed += delta
	var prog: float = clampf(_telegraph_elapsed / maxf(0.1, _telegraph_duration), 0.0, 1.0)
	if _telegraph_ring != null and _telegraph_ring.visible and _telegraph_mat != null:
		var s: float = _telegraph_radius * lerpf(0.35, 1.0, prog)
		_telegraph_ring.scale = Vector3(s, 1.0, s)
		_telegraph_mat.albedo_color = Color(1.0, lerpf(0.55, 0.12, prog), 0.08, lerpf(0.28, 0.72, prog))

	if _telegraph_elapsed >= _telegraph_duration:
		_launch_attack(player_node)


func _launch_attack(player_node: Node3D) -> void:
	_state = State.ATTACK
	_attack_hit_fired = false
	var fwd: Vector3 = -_rig_pivot.global_transform.basis.z.normalized()
	if player_node != null:
		var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
		if to_p.length_squared() > 0.01:
			fwd = to_p.normalized()
			_rig_pivot.rotation.y = atan2(-fwd.x, -fwd.z)

	var am: Node = get_node_or_null("/root/AudioManager")
	var spd_mult: float = 1.18 if _phase >= 2 else 1.0
	_attack_lunge_vel = Vector3.ZERO

	match _active_move:
		"ranged_arrow":
			_rig.play_action("Bow_Shoot", 0.06, 1.15)
			_attack_hit_delay = 0.14
			_state_timer = 0.58
			if am != null:
				am.call("play_sfx", "bow_shoot", -6.0)
		"ranged_fireball", "boss_fire_fan":
			_rig.play_action("Spell_Heavy", 0.07, 1.15 * spd_mult)
			_attack_hit_delay = 0.22 / spd_mult
			_state_timer = 0.68 / spd_mult
			if am != null:
				am.call("play_sfx", "fire_cast", -4.0)
		"ranged_astral":
			_rig.play_action("Spell_Cast", 0.07, 1.2)
			_attack_hit_delay = 0.16
			_state_timer = 0.56
			if am != null:
				am.call("play_sfx", "spell_cast", -5.5)
		"boss_lightning", "boss_meteors":
			_rig.play_action("Spell_Channel", 0.08, 1.1 * spd_mult)
			_attack_hit_delay = 0.18
			_state_timer = 0.72 / spd_mult
			if am != null:
				am.call("play_sfx", "electric_cast", -3.0)
		"boss_blink_fire":
			_rig.play_action("Spell_Heavy", 0.06, 1.25)
			_attack_hit_delay = 0.12
			_state_timer = 0.58
			if am != null:
				am.call("play_sfx", "fire_cast", -3.0)
		"ground_slam", "boss_slam", "boss_quake":
			_rig.play_action("Heavy_Smash", 0.07, 1.15 * spd_mult)
			_attack_lunge_vel = fwd * 4.2
			_attack_hit_delay = 0.44 / spd_mult
			_state_timer = 0.96 / spd_mult
			if am != null:
				am.call("play_sfx", "heavy_swing", -3.0)
		"shield_charge":
			_rig.play_action("Shield_Dash", 0.06, 1.15 * spd_mult)
			_attack_lunge_vel = fwd * 10.5
			_attack_hit_delay = 0.22
			_state_timer = 0.72
			if am != null:
				am.call("play_sfx", "heavy_swing", -3.0)
		"heavy_cleave":
			_rig.play_action("Heavy_Cleave" if (_move_cycle % 2 == 0) else "Heavy_Spin", 0.07, 1.05 * spd_mult)
			_attack_lunge_vel = fwd * 4.5
			_attack_hit_delay = 0.34 / spd_mult
			_state_timer = 0.76 / spd_mult
			if am != null:
				am.call("play_sfx", "heavy_swing", -4.0)
		"claw_lunge":
			_rig.play_action("Claw_Rip", 0.06, 1.25)
			_attack_lunge_vel = fwd * 6.8
			_attack_hit_delay = 0.26
			_state_timer = 0.62
			if am != null:
				am.call("play_sfx", "sword_swing", -5.0)
		_:
			_rig.play_action("Attack_A" if (_move_cycle % 2 == 0) else "Attack_B", 0.06, 1.08 * spd_mult)
			_attack_lunge_vel = fwd * 3.8
			_attack_hit_delay = 0.20 / spd_mult
			_state_timer = 0.58 / spd_mult
			if am != null:
				am.call("play_sfx", "sword_swing", -5.5)


func _process_attack(delta: float, player_node: Node3D) -> void:
	velocity.x = move_toward(velocity.x, _attack_lunge_vel.x, 22.0 * delta)
	velocity.z = move_toward(velocity.z, _attack_lunge_vel.z, 22.0 * delta)
	_attack_lunge_vel = _attack_lunge_vel.move_toward(Vector3.ZERO, 18.0 * delta)

	if not _attack_hit_fired:
		_attack_hit_delay -= delta
		if _attack_hit_delay <= 0.0:
			_attack_hit_fired = true
			_hide_telegraph()
			_fire_enemy_hit(player_node)

	_state_timer -= delta
	if _state_timer <= 0.0:
		_hide_telegraph()
		# Chain follow-up combo strike immediately if player is still in threat range!
		if _combo_remaining > 0 and player_node != null and is_instance_valid(player_node):
			var d_follow: float = global_position.distance_to(player_node.global_position)
			var max_follow: float = float(_cfg.get("attack_range", 2.5)) + 3.0
			if d_follow <= max_follow:
				_combo_remaining -= 1
				_chain_combo_attack(player_node)
				return
		_combo_remaining = 0
		var base_cd: float = float(_cfg.get("attack_cd", 1.15))
		_attack_cd_timer = base_cd * (0.68 if _phase >= 2 else 1.0) * randf_range(0.82, 1.08)
		_state = State.STRAFE
		_state_timer = randf_range(0.32, 0.72)


func _chain_combo_attack(player_node: Node3D) -> void:
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	var dist: float = to_p.length()
	var role: String = str(_cfg.get("role", "scout"))
	_move_cycle += 1
	_telegraph_radius = 0.0
	_telegraph_pos = player_node.global_position

	if role == "boss_warlord":
		if _combo_remaining == 0:
			_active_move = "boss_slam"
			_telegraph_duration = 0.44
			_telegraph_radius = 4.8
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.0)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.24
	elif role == "boss_crusher":
		if _combo_remaining == 0:
			_active_move = "boss_quake"
			_telegraph_duration = 0.48
			_telegraph_radius = 5.4
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.2)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.26
	elif role == "brute":
		_active_move = "heavy_cleave"
		_telegraph_duration = 0.28
	elif role == "skirmisher":
		_active_move = "claw_lunge"
		_telegraph_duration = 0.22
	else:
		_active_move = "melee_light"
		_telegraph_duration = 0.22

	_state = State.TELEGRAPH
	_telegraph_elapsed = 0.0
	if _telegraph_radius > 0.5:
		_show_telegraph(_telegraph_pos, _telegraph_radius)
	if _rig != null:
		_rig.travel_idle(0.06)


func _fire_enemy_hit(player_node: Node3D) -> void:
	var dmg: int = int(_cfg.get("damage", 15))
	var world_node: Node = get_parent()
	var am: Node = get_node_or_null("/root/AudioManager")
	var fwd: Vector3 = -_rig_pivot.global_transform.basis.z.normalized()

	# Ranged & Boss Spell Attacks
	if _active_move == "ranged_arrow" or _active_move == "ranged_fireball" or _active_move == "ranged_astral" or _active_move == "boss_fire_fan":
		if player_node == null:
			return
		var origin: Vector3 = _rig.get_left_hand_world_pos() if _active_move == "ranged_arrow" else _rig.get_right_hand_world_pos()
		origin += fwd * 0.45 + Vector3(0.0, 0.12, 0.0)
		var target_pt: Vector3 = player_node.global_position + Vector3(0.0, 1.05, 0.0)
		var dir: Vector3 = (target_pt - origin).normalized()
		if _active_move == "ranged_arrow":
			if _move_cycle % 2 == 0:
				for deg in [-4.0, 4.0]:
					CombatProjectile.launch(world_node, "arrow_a", origin, (dir + Vector3(0.0, 0.04, 0.0)).rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.85)), self, true)
			else:
				CombatProjectile.launch(world_node, "arrow_a", origin, dir + Vector3(0.0, 0.04, 0.0), dmg, self, true)
		elif _active_move == "ranged_fireball":
			if _move_cycle % 2 == 0:
				for deg in [-8.5, 8.5]:
					CombatProjectile.launch(world_node, "fireball", origin, dir.rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.85)), self, true)
			else:
				CombatProjectile.launch(world_node, "fireball", origin, dir, dmg, self, true)
		elif _active_move == "ranged_astral":
			for deg in [-8.0, 0.0, 8.0]:
				CombatProjectile.launch(world_node, "arcane_bolt", origin, dir.rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.72)), self, true)
		elif _active_move == "boss_fire_fan":
			var angles: PackedFloat32Array = PackedFloat32Array([-16.0, 0.0, 16.0])
			if _phase >= 2:
				angles = PackedFloat32Array([-24.0, -12.0, 0.0, 12.0, 24.0])
			for deg in angles:
				CombatProjectile.launch(world_node, "fireball", origin, dir.rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.85)), self, true)
		return

	if _active_move == "boss_lightning":
		var pos: Vector3 = _telegraph_pos
		if terrain_ref != null:
			pos.y = terrain_ref.get_height(pos.x, pos.z)
		BillboardVFX.spawn(world_node, "lightning_strike", pos + Vector3(0.0, 1.9, 0.0), 1.5)
		BillboardVFX.spawn(world_node, "heavy_hit", pos + Vector3(0.0, 0.5, 0.0), 1.2)
		if am != null:
			am.call("play_sfx", "electric_hit", -2.0)
		if player_node != null and player_node.global_position.distance_to(pos) <= _telegraph_radius:
			player_node.call("take_damage", int(round(float(dmg) * 1.25)), (player_node.global_position - pos).normalized(), "lightning", self)
		return

	if _active_move == "boss_meteors":
		var pos: Vector3 = _telegraph_pos
		if terrain_ref != null:
			pos.y = terrain_ref.get_height(pos.x, pos.z)
		BillboardVFX.spawn(world_node, "star_constellation", pos + Vector3(0.0, 2.5, 0.0), 1.65)
		for k in 5:
			var ang: float = float(k) * TAU / 5.0 + randf() * 0.4
			var land_pt: Vector3 = pos + Vector3(cos(ang) * 2.5, 0.0, sin(ang) * 2.5)
			var sky_pt: Vector3 = land_pt + Vector3(cos(ang) * 1.6, 10.5 + float(k) * 1.8, sin(ang) * 1.6)
			CombatProjectile.launch(world_node, "star_meteor", sky_pt, (land_pt - sky_pt).normalized(), int(round(float(dmg) * 0.95)), self, true)
		return

	if _active_move == "boss_blink_fire":
		BillboardVFX.spawn(world_node, "fire_burst", global_position + Vector3(0.0, 0.9, 0.0), 1.5)
		if am != null:
			am.call("play_sfx", "fire_hit", -2.5)
		if player_node != null and player_node.global_position.distance_to(global_position) <= 4.0:
			player_node.call("take_damage", dmg, (player_node.global_position - global_position).normalized(), "fire", self)
		# Fiery teleport step back to kiting distance inside the arena!
		var retreat_dir: Vector3 = -fwd.rotated(Vector3.UP, randf_range(-0.6, 0.6))
		var dest: Vector3 = camp_origin + (global_position + retreat_dir * 8.5 - camp_origin).limit_length(12.5)
		if terrain_ref != null:
			dest.y = terrain_ref.get_height(dest.x, dest.z) + 0.1
		global_position = dest
		BillboardVFX.spawn(world_node, "fire_flame", global_position + Vector3(0.0, 1.0, 0.0), 1.3)
		return

	# Ground-Slam / Boss Quake AoE!
	if _active_move == "ground_slam" or _active_move == "boss_slam" or _active_move == "boss_quake":
		var impact_pt: Vector3 = _telegraph_pos
		if terrain_ref != null:
			impact_pt.y = terrain_ref.get_height(impact_pt.x, impact_pt.z)
		BillboardVFX.spawn(world_node, "heavy_hit", impact_pt + Vector3(0.0, 0.45, 0.0), 1.65)
		if _active_move == "boss_quake":
			BillboardVFX.spawn(world_node, "magma_eruption", impact_pt + Vector3(0.0, 0.45, 0.0), 1.55)
		if am != null:
			am.call("play_ground_slam", "hammer" if _active_move == "boss_quake" else "axe")
		if player_node != null:
			var dist_p: float = Vector2(player_node.global_position.x - impact_pt.x, player_node.global_position.z - impact_pt.z).length()
			if dist_p <= _telegraph_radius:
				var push: Vector3 = (player_node.global_position - impact_pt).normalized()
				player_node.call("take_damage", int(round(float(dmg) * 1.35)), push, "heavy", self)
		return

	# Standard Melee / Cleave / Claw / Shield Charge Hit Check (Parryable!)
	if player_node == null:
		return
	var reach: float = float(_cfg.get("attack_range", 2.5)) + (0.95 if _active_move == "heavy_cleave" or _active_move == "shield_charge" else 0.45)
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	if to_p.length() <= reach and to_p.normalized().dot(fwd) > 0.12:
		var mult: float = 1.25 if (_active_move == "heavy_cleave" or _active_move == "shield_charge") else 1.0
		player_node.call("take_damage", int(round(float(dmg) * mult)), to_p.normalized(), "melee", self)


func _process_stagger(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	if _is_broken:
		return
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = State.CHASE


func _process_return(delta: float, player_node: Node3D) -> void:
	var to_home := Vector3(camp_origin.x - global_position.x, 0.0, camp_origin.z - global_position.z)
	if to_home.length() < 1.8:
		_hp = _max_hp
		_break_val = _break_max
		_is_broken = false
		_break_recovery_timer = 0.0
		_phase = 1
		if _rig != null:
			_rig.set_enraged_glow(false)
		_update_hp_visuals()
		_update_break_visuals()
		_state = State.IDLE
		_state_timer = 1.5
		if _boss_hud_active:
			_end_boss_hud(false)
		return
	var dir: Vector3 = to_home.normalized()
	var spd: float = float(_cfg.get("speed", 4.0)) * 1.15
	velocity.x = move_toward(velocity.x, dir.x * spd, 16.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 16.0 * delta)
	_face_direction(dir, 8.0 * delta)
	if _rig != null:
		_rig.travel("Jog", 0.16)
	# Heal softly while resetting back to camp
	_hp = minf(_max_hp, _hp + _max_hp * 0.18 * delta)
	_update_hp_visuals()
	if player_node != null and _can_aggro_player(player_node) and to_home.length() < 10.0:
		_enter_chase()


func _trigger_boss_phase_2() -> void:
	_phase = 2
	if _rig != null:
		_rig.set_enraged_glow(true)
	var parent: Node = get_parent()
	BillboardVFX.spawn(parent, "explosion_big", global_position + Vector3(0.0, 1.3, 0.0), 1.45)
	BillboardVFX.spawn(parent, "sanctuary_ring", global_position + Vector3(0.0, 1.1, 0.0), 1.65)
	DamageNumber.spawn(parent, get_lock_point() + Vector3(0.0, 0.7, 0.0), "PHASE 2: ENRAGED!", "crit")
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "enemy_death", -2.0)
		am.call("play_sfx", "buff_aura", -3.0)
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call("notify", "%s enters Phase 2 — ENRAGED!" % display_name)
		gm.emit_signal("boss_hp_updated", _hp, _max_hp, _phase)

	# Summon 2 themed minions once for Warlord & Cinderlord!
	if not _summoned_phase_2:
		_summoned_phase_2 = true
		var role: String = str(_cfg.get("role", ""))
		var minion_arch: String = ""
		if role == "boss_warlord":
			minion_arch = "puglin_scout"
		elif role == "boss_cinderlord":
			minion_arch = "ember_imp"
		if not minion_arch.is_empty() and parent != null:
			for s in [-1.0, 1.0]:
				var m_pos: Vector3 = global_position + Vector3(s * 3.8, 0.0, 2.2)
				if terrain_ref != null:
					m_pos.y = terrain_ref.get_height(m_pos.x, m_pos.z) + 0.12
				var minion := EnemyBase.new()
				minion.configure(minion_arch, camp_origin, terrain_ref, true)
				parent.add_child(minion)
				minion.global_position = m_pos
				BillboardVFX.spawn(parent, "arcane_burst", m_pos + Vector3(0.0, 0.9, 0.0), 1.0)


func _die() -> void:
	_state = State.DEAD
	_death_timer = 2.6
	_hide_telegraph()
	set_locked_on(false)
	if _hp_bar_root != null:
		_hp_bar_root.visible = false
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	if _rig != null:
		_rig.set_hit_flash(0.0)
		_rig.play_action("Death", 0.08, 1.0)

	var parent: Node = get_parent()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "enemy_death", -2.0 if is_boss else -5.0)
	BillboardVFX.spawn(parent, "explosion_big" if is_boss else "dummy_stars", global_position + Vector3(0.0, 1.1, 0.0), 1.55 if is_boss else 1.1)
	if is_boss:
		BillboardVFX.spawn(parent, "explosion_2", global_position + Vector3(0.0, 1.4, 0.0), 1.45)
		BillboardVFX.spawn(parent, "dithered_fire", global_position + Vector3(0.0, 0.9, 0.0), 1.35)

	# Award XP & mark Boss victory!
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		var xp_amt: int = int(_cfg.get("xp", 30))
		gm.call("record_enemy_kill", xp_amt)
		DamageNumber.spawn(parent, global_position + Vector3(0.0, 2.1, 0.0), "+%d XP" % xp_amt, "parry")
		if is_boss:
			var first_kill: bool = not bool(gm.call("is_boss_defeated", boss_id))
			gm.call("mark_boss_defeated", boss_id)
			_end_boss_hud(true)
			var rw: String = str(_cfg.get("reward_weapon", ""))
			var ro: String = str(_cfg.get("reward_offhand", ""))
			var unlocked_msg: Array[String] = []
			if not rw.is_empty() and bool(gm.call("unlock_weapon", rw, false)):
				var wcat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary
				unlocked_msg.append(str((wcat.get(rw, {}) as Dictionary).get("name", rw)))
			if not ro.is_empty() and bool(gm.call("unlock_offhand", ro, false)):
				var scat: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
				unlocked_msg.append(str((scat.get(ro, {}) as Dictionary).get("name", ro)))
			if first_kill and not unlocked_msg.is_empty():
				gm.call("notify", "BOSS SLAIN: %s! Unlocked: %s!" % [display_name, ", ".join(unlocked_msg)])
			else:
				gm.call("notify", "VICTORY! %s has been vanquished!" % display_name)
			var sm: Node = get_node_or_null("/root/SaveManager")
			if sm != null:
				sm.call("save_game")
			gm.call("add_bag_item", "iron_ingot", 2)
			gm.call("add_bag_item", "ember_shard", 2)
		elif not ignore_outpost_safe_zone:
			var roll: float = randf()
			if roll < 0.24:
				gm.call("add_bag_item", "iron_ingot", 1)
				DamageNumber.spawn(parent, global_position + Vector3(0.0, 2.45, 0.0), "+1 Iron Ingot", "normal")
			elif roll < 0.44:
				gm.call("add_bag_item", "sunleaf_herb", 1)
				DamageNumber.spawn(parent, global_position + Vector3(0.0, 2.45, 0.0), "+1 Sunleaf Herb", "heal")
			elif enemy_level >= 3 and roll < 0.56:
				gm.call("add_bag_item", "ember_shard", 1)
				DamageNumber.spawn(parent, global_position + Vector3(0.0, 2.45, 0.0), "+1 Ember Shard", "crit")

	# Spawn physical 3D Loot Drops!
	_spawn_loot_drops()
	enemy_died.emit(self)


func _spawn_loot_drops() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var gold_amt: int = int(_cfg.get("gold", 12))
	if is_boss:
		LootDrop.spawn(parent, global_position + Vector3(0.0, 0.6, 0.0), "boss_chalice", gold_amt)
		LootDrop.spawn(parent, global_position + Vector3(0.9, 0.6, 0.4), "health_potion", 1)
		LootDrop.spawn(parent, global_position + Vector3(-0.9, 0.6, 0.4), "mana_orb", 75)
		BillboardVFX.spawn(parent, "loot_burst", global_position + Vector3(0.0, 1.3, 0.0), 1.6)
	else:
		LootDrop.spawn(parent, global_position + Vector3(0.0, 0.5, 0.0), "gold", gold_amt)
		var roll: float = randf()
		if roll < 0.28:
			LootDrop.spawn(parent, global_position + Vector3(0.5, 0.5, 0.0), "health_potion", 1)
		elif roll < 0.56:
			LootDrop.spawn(parent, global_position + Vector3(-0.5, 0.5, 0.0), "mana_orb", 45)


func _process_death(delta: float) -> void:
	_death_timer -= delta
	if _death_timer < 0.8 and _rig_pivot != null:
		_rig_pivot.position.y -= delta * 0.55
	if _death_timer <= 0.0:
		queue_free()


func _enter_chase() -> void:
	_state = State.CHASE
	if _hp_bar_root != null and not is_boss:
		_hp_bar_root.visible = true
	if is_boss and not _boss_hud_active:
		_start_boss_hud()


func _enter_return() -> void:
	_hide_telegraph()
	_state = State.RETURN
	if _hp_bar_root != null:
		_hp_bar_root.visible = false


func _start_boss_hud() -> void:
	_boss_hud_active = true
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		gm.emit_signal("boss_encounter_started", display_name, display_title, _hp, _max_hp)
		var rec_ratio: float = clampf(1.0 - (_break_recovery_timer / maxf(0.1, _break_recovery_dur)), 0.0, 1.0) if _is_broken else 0.0
		gm.emit_signal("boss_break_updated", _break_val, _break_max, _is_broken, rec_ratio)


func _end_boss_hud(victory: bool) -> void:
	if not _boss_hud_active:
		return
	_boss_hud_active = false
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		gm.emit_signal("boss_encounter_ended", victory, display_name)


func _alert_nearby_allies() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if n != self and n is EnemyBase and is_instance_valid(n):
			var other: EnemyBase = n as EnemyBase
			if other.is_alive() and other.global_position.distance_to(global_position) < 18.0:
				other.alert_from_pack()


func _can_aggro_player(player_node: Node3D) -> bool:
	if player_node == null or not is_instance_valid(player_node):
		return false
	if player_node.has_method("is_dead") and bool(player_node.call("is_dead")):
		return false
	if not ignore_outpost_safe_zone and Vector2(player_node.global_position.x, player_node.global_position.z).length() < OUTPOST_SAFE_RADIUS:
		return false
	return global_position.distance_to(player_node.global_position) <= float(_cfg.get("aggro_range", 15.0))


func _should_leash(player_node: Node3D) -> bool:
	if player_node == null or not is_instance_valid(player_node):
		return true
	if player_node.has_method("is_dead") and bool(player_node.call("is_dead")):
		return true
	if not ignore_outpost_safe_zone and Vector2(player_node.global_position.x, player_node.global_position.z).length() < OUTPOST_SAFE_RADIUS:
		return true
	if global_position.distance_to(camp_origin) > LEASH_DISTANCE:
		return true
	return false


func _steer_around_obstacles(desired_dir: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + desired_dir * 2.1)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	if space.intersect_ray(q).is_empty():
		return desired_dir
	var left_d: Vector3 = desired_dir.rotated(Vector3.UP, 0.72)
	var right_d: Vector3 = desired_dir.rotated(Vector3.UP, -0.72)
	var ql := PhysicsRayQueryParameters3D.create(origin, origin + left_d * 2.2)
	ql.collision_mask = 1
	ql.exclude = [get_rid()]
	if space.intersect_ray(ql).is_empty():
		return left_d
	return right_d


func _face_direction(dir: Vector3, weight: float) -> void:
	if _rig_pivot != null and dir.length_squared() > 0.001:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		_rig_pivot.rotation.y = lerp_angle(_rig_pivot.rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _get_player() -> Node3D:
	var n: Node = get_tree().get_first_node_in_group("player")
	return n as Node3D if n is Node3D and is_instance_valid(n) else null


func _update_hp_visuals() -> void:
	var ratio: float = clampf(_hp / maxf(1.0, _max_hp), 0.0, 1.0)
	if _hp_fill_mesh != null:
		_hp_fill_mesh.scale.x = maxf(0.001, ratio)
		_hp_fill_mesh.position.x = -(1.0 - ratio) * 0.57
	if _hp_bar_root != null and not is_boss and _hp < _max_hp and _hp > 0.0:
		_hp_bar_root.visible = true
	if is_boss and _boss_hud_active:
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null:
			gm.emit_signal("boss_hp_updated", _hp, _max_hp, _phase)


func _update_break_visuals() -> void:
	var rec_ratio: float = clampf(1.0 - (_break_recovery_timer / maxf(0.1, _break_recovery_dur)), 0.0, 1.0)
	var ratio: float = rec_ratio if _is_broken else clampf(_break_val / maxf(1.0, _break_max), 0.0, 1.0)
	if _break_fill_mesh != null:
		_break_fill_mesh.scale.x = maxf(0.001, ratio)
		_break_fill_mesh.position.x = -(1.0 - ratio) * 0.57
	if _break_fill_mat != null:
		_break_fill_mat.albedo_color = Color(0.32, 0.94, 1.0, 1.0) if _is_broken else Color(0.98, 0.78, 0.20, 1.0)
	if _hp_name_lbl != null:
		if _is_broken:
			_hp_name_lbl.text = "BROKEN! (1.5x) — %s" % display_name
			_hp_name_lbl.modulate = Color(0.45, 0.95, 1.0)
		else:
			_hp_name_lbl.text = "Lv.%d %s" % [enemy_level, display_name]
			_hp_name_lbl.modulate = Color(0.98, 0.90, 0.68)
	if is_boss and _boss_hud_active:
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null:
			gm.emit_signal("boss_break_updated", _break_val, _break_max, _is_broken, rec_ratio)


func _build_world_hp_bar(height_y: float) -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, height_y, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	# Dark bronze backing frame housing BOTH HP bar (top) and Guard/Break bar (bottom)!
	var bg := MeshInstance3D.new()
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(1.24, 0.23)
	var bg_m := StandardMaterial3D.new()
	bg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_m.albedo_color = Color(0.08, 0.06, 0.06, 0.94)
	bg_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_q.material = bg_m
	bg.mesh = bg_q
	_hp_bar_root.add_child(bg)

	# Crimson HP fill bar (top row, left-anchored at all 360-degree camera angles!)
	_hp_fill_mesh = MeshInstance3D.new()
	var fg_q := QuadMesh.new()
	fg_q.size = Vector2(1.14, 0.092)
	var fg_m := StandardMaterial3D.new()
	fg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_m.albedo_color = Color(0.92, 0.20, 0.18, 1.0)
	fg_m.no_depth_test = true
	fg_m.render_priority = 6
	fg_q.material = fg_m
	_hp_fill_mesh.mesh = fg_q
	_hp_fill_mesh.position = Vector3(0.0, 0.036, 0.01)
	_hp_bar_root.add_child(_hp_fill_mesh)

	# Golden-Amber Guard / Break Bar (bottom row — drains heavily on Parry, refills Cyan while Broken!)
	_break_fill_mesh = MeshInstance3D.new()
	var br_q := QuadMesh.new()
	br_q.size = Vector2(1.14, 0.060)
	_break_fill_mat = StandardMaterial3D.new()
	_break_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_break_fill_mat.albedo_color = Color(0.98, 0.78, 0.20, 1.0)
	_break_fill_mat.no_depth_test = true
	_break_fill_mat.render_priority = 6
	br_q.material = _break_fill_mat
	_break_fill_mesh.mesh = br_q
	_break_fill_mesh.position = Vector3(0.0, -0.056, 0.01)
	_hp_bar_root.add_child(_break_fill_mesh)

	_hp_name_lbl = Label3D.new()
	_hp_name_lbl.text = "Lv.%d %s" % [enemy_level, display_name]
	_hp_name_lbl.font_size = 24
	_hp_name_lbl.pixel_size = 0.0055
	_hp_name_lbl.position = Vector3(0.0, 0.23, 0.0)
	_hp_name_lbl.shaded = false
	_hp_name_lbl.outline_size = 6
	_hp_name_lbl.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
	_hp_name_lbl.modulate = Color(0.98, 0.90, 0.68)
	_hp_bar_root.add_child(_hp_name_lbl)


func _build_lock_reticle(height_y: float, radius: float) -> void:
	_lock_reticle = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.80
	torus.outer_radius = radius * 0.94
	torus.rings = 16
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.90, 0.35, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.22)
	mat.emission_energy_multiplier = 2.8
	mat.no_depth_test = true
	mat.render_priority = 7
	torus.material = mat
	_lock_reticle.mesh = torus
	_lock_reticle.position = Vector3(0.0, height_y, 0.0)
	_lock_reticle.visible = false
	add_child(_lock_reticle)


func _build_telegraph_ring() -> void:
	_telegraph_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.05
	cyl.radial_segments = 24
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.albedo_color = Color(1.0, 0.22, 0.10, 0.55)
	_telegraph_mat.emission_enabled = true
	_telegraph_mat.emission = Color(1.0, 0.28, 0.08)
	_telegraph_mat.emission_energy_multiplier = 2.0
	cyl.material = _telegraph_mat
	_telegraph_ring.mesh = cyl
	_telegraph_ring.top_level = true
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)


func _show_telegraph(pos: Vector3, radius: float) -> void:
	if _telegraph_ring == null:
		return
	var y: float = terrain_ref.get_height(pos.x, pos.z) + 0.09 if terrain_ref != null else pos.y + 0.09
	_telegraph_ring.global_position = Vector3(pos.x, y, pos.z)
	_telegraph_ring.scale = Vector3(radius * 0.35, 1.0, radius * 0.35)
	_telegraph_ring.visible = true


func _hide_telegraph() -> void:
	if _telegraph_ring != null:
		_telegraph_ring.visible = false
