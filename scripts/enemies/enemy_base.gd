class_name EnemyBase
extends CharacterBody3D
## Smart ARPG Enemy & Multi-Phase Biome Boss Controller.
## Supports all 6 regular Bestiary roles + 3 Biome Bosses with:
## - Distance sleep culling (>92m) & Outpost Safe-Haven leash (36m)
## - Readable 3D ground danger telegraph rings before heavy/boss slams
## - Perfect Parry counter-stagger (1.7s stun + 1.5x vulnerability!)
## - Smooth terrain-following chase, obstacle steering, lateral combat strafing
## - Compact world-space floating HP bar, Lock-On reticle, Hit Flash, & 3D Loot Drops.

signal enemy_died(enemy: EnemyBase)

const SLEEP_DISTANCE := 92.0
const OUTPOST_SAFE_RADIUS := 36.0
const LEASH_DISTANCE := 44.0

const ARCHETYPES: Dictionary = {
	"forest_imp": {
		"name": "Forest Imp", "title": "", "level": 1, "is_boss": false,
		"species": "imp", "tex_var": 2, "scale": 0.92,
		"hp": 85.0, "damage": 13, "speed": 4.9, "xp": 28, "gold": 10,
		"aggro_range": 15.0, "attack_range": 2.35, "preferred_range": 1.9, "is_ranged": false,
		"poise_max": 28.0, "attack_cd": 1.45,
		"weapon": "res://assets/models/weapons/dagger_A.gltf", "w_kind": "dagger",
		"offhand": "", "o_kind": "",
		"emissive": Color(0.55, 1.0, 0.35), "emissive_e": 1.5,
		"role": "skirmisher",
	},
	"puglin_scout": {
		"name": "Puglin Scout", "title": "", "level": 1, "is_boss": false,
		"species": "puglin", "tex_var": 1, "scale": 1.08,
		"hp": 95.0, "damage": 14, "speed": 4.4, "xp": 30, "gold": 12,
		"aggro_range": 15.0, "attack_range": 2.25, "preferred_range": 1.85, "is_ranged": false,
		"poise_max": 36.0, "attack_cd": 1.60,
		"weapon": "res://assets/models/weapons/sword_A.gltf", "w_kind": "melee",
		"offhand": "res://assets/models/props/Shield_Wooden.gltf", "o_kind": "shield_wood",
		"emissive": Color(0.95, 0.85, 0.32), "emissive_e": 1.4,
		"role": "scout",
	},
	"puglin_marksman": {
		"name": "Puglin Marksman", "title": "", "level": 2, "is_boss": false,
		"species": "puglin", "tex_var": 2, "scale": 1.08,
		"hp": 82.0, "damage": 16, "speed": 4.2, "xp": 36, "gold": 15,
		"aggro_range": 20.0, "attack_range": 16.5, "preferred_range": 11.5, "is_ranged": true,
		"poise_max": 24.0, "attack_cd": 2.15,
		"weapon": "res://assets/models/weapons/bow_A_withString.gltf", "w_kind": "bow",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.56, 0.25), "emissive_e": 1.5,
		"role": "archer",
	},
	"puglin_brute": {
		"name": "Puglin Brute", "title": "", "level": 3, "is_boss": false,
		"species": "puglin", "tex_var": 3, "scale": 1.38,
		"hp": 195.0, "damage": 24, "speed": 3.55, "xp": 58, "gold": 24,
		"aggro_range": 16.0, "attack_range": 2.95, "preferred_range": 2.35, "is_ranged": false,
		"poise_max": 75.0, "attack_cd": 2.10,
		"weapon": "res://assets/models/weapons/hammer_B.gltf", "w_kind": "heavy",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.62, 0.22), "emissive_e": 1.7,
		"role": "brute",
	},
	"ember_imp": {
		"name": "Ember Imp", "title": "", "level": 3, "is_boss": false,
		"species": "imp", "tex_var": 1, "scale": 0.96,
		"hp": 115.0, "damage": 20, "speed": 4.3, "xp": 52, "gold": 20,
		"aggro_range": 19.0, "attack_range": 15.5, "preferred_range": 10.5, "is_ranged": true,
		"poise_max": 32.0, "attack_cd": 2.35,
		"weapon": "res://assets/models/weapons/wand_A.gltf", "w_kind": "magic",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.42, 0.12), "emissive_e": 2.4,
		"role": "pyro",
	},
	"astral_imp": {
		"name": "Astral Imp", "title": "", "level": 4, "is_boss": false,
		"species": "imp", "tex_var": 3, "scale": 1.0,
		"hp": 140.0, "damage": 23, "speed": 4.5, "xp": 66, "gold": 26,
		"aggro_range": 20.0, "attack_range": 16.5, "preferred_range": 11.0, "is_ranged": true,
		"poise_max": 38.0, "attack_cd": 2.15,
		"weapon": "res://assets/models/weapons/staff_B.gltf", "w_kind": "magic",
		"offhand": "", "o_kind": "",
		"emissive": Color(0.54, 0.88, 1.0), "emissive_e": 2.5,
		"role": "astral",
	},
	"boss_thornhide": {
		"name": "Thornhide", "title": "Puglin Warlord of the Arch", "level": 4, "is_boss": true,
		"boss_id": "boss_thornhide", "species": "puglin", "tex_var": 1, "scale": 1.78,
		"hp": 580.0, "damage": 28, "speed": 4.2, "xp": 220, "gold": 110,
		"aggro_range": 22.0, "attack_range": 3.55, "preferred_range": 2.8, "is_ranged": false,
		"poise_max": 120.0, "attack_cd": 1.85,
		"weapon": "res://assets/models/weapons/axe_C.gltf", "w_kind": "heavy",
		"offhand": "res://assets/models/weapons/shield_C.gltf", "o_kind": "shield",
		"emissive": Color(0.62, 1.0, 0.30), "emissive_e": 2.2,
		"role": "boss_warlord",
		"reward_weapon": "axe_c", "reward_offhand": "shield_c",
	},
	"boss_skarok": {
		"name": "Skarok", "title": "Badlands Ironcrusher", "level": 5, "is_boss": true,
		"boss_id": "boss_skarok", "species": "puglin", "tex_var": 3, "scale": 1.88,
		"hp": 680.0, "damage": 34, "speed": 3.9, "xp": 280, "gold": 145,
		"aggro_range": 24.0, "attack_range": 3.85, "preferred_range": 3.0, "is_ranged": false,
		"poise_max": 150.0, "attack_cd": 2.05,
		"weapon": "res://assets/models/weapons/hammer_C.gltf", "w_kind": "heavy",
		"offhand": "", "o_kind": "",
		"emissive": Color(1.0, 0.66, 0.18), "emissive_e": 2.4,
		"role": "boss_crusher",
		"reward_weapon": "hammer_c", "reward_offhand": "",
	},
	"boss_malakor": {
		"name": "Malakor", "title": "Cinderlord of the Grove", "level": 6, "is_boss": true,
		"boss_id": "boss_malakor", "species": "imp", "tex_var": 1, "scale": 1.85,
		"hp": 820.0, "damage": 36, "speed": 4.6, "xp": 400, "gold": 220,
		"aggro_range": 26.0, "attack_range": 17.0, "preferred_range": 9.5, "is_ranged": true,
		"poise_max": 135.0, "attack_cd": 1.95,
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

var _cfg: Dictionary = {}
var _rig: EnemyRig = null
var _rig_pivot: Node3D = null
var _col_shape: CollisionShape3D = null
var _hp_bar_root: Node3D = null
var _hp_fill_mesh: MeshInstance3D = null
var _hp_name_lbl: Label3D = null
var _lock_reticle: MeshInstance3D = null
var _telegraph_ring: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null

var _state: State = State.IDLE
var _max_hp: float = 100.0
var _hp: float = 100.0
var _poise: float = 40.0
var _poise_max: float = 40.0
var _phase: int = 1
var _boss_hud_active: bool = false
var _summoned_phase_2: bool = false

var _patrol_target := Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cd_timer: float = 0.0
var _strafe_dir: float = 1.0
var _hit_flash_timer: float = 0.0
var _knockback_vel := Vector3.ZERO
var _stagger_vuln_timer: float = 0.0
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
	_max_hp = float(_cfg.get("hp", 90.0))
	_hp = _max_hp
	_poise_max = float(_cfg.get("poise_max", 35.0))
	_poise = _poise_max
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0
	_attack_cd_timer = randf_range(0.3, 0.9)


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
	_patrol_target = camp_origin


func is_alive() -> bool:
	return _state != State.DEAD and _hp > 0.0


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


## Called by PlayerController when the player lands a timed [V] Perfect Parry on our melee attack!
func on_parried_by_player() -> void:
	if _state == State.DEAD:
		return
	_hide_telegraph()
	_state = State.STAGGER
	_state_timer = 1.75
	_stagger_vuln_timer = 1.85
	_poise = 0.0
	_attack_hit_fired = true
	_attack_lunge_vel = Vector3.ZERO
	if _rig != null:
		_rig.play_action("Stagger", 0.05, 1.0)
	var parent: Node = get_parent()
	BillboardVFX.spawn(parent, "dummy_stars", get_lock_point() + Vector3(0.0, 0.35, 0.0), 1.15)
	DamageNumber.spawn(parent, get_lock_point() + Vector3(0.0, 0.55, 0.0), "STAGGERED!", "parry")


func take_damage(amount: int, hit_dir: Vector3 = Vector3.ZERO, dmg_kind: String = "normal", is_heavy: bool = false) -> void:
	if _state == State.DEAD:
		return

	# Vulnerability bonus when staggered by a Perfect Parry!
	var final_dmg: int = amount
	var show_kind: String = dmg_kind
	if _stagger_vuln_timer > 0.0:
		final_dmg = int(round(float(amount) * 1.5))
		show_kind = "crit"
		_stagger_vuln_timer = 0.0

	# Puglin Scout wooden shield briefly reduces light frontal hits if blocking
	if _state == State.STRAFE and str(_cfg.get("role", "")) == "scout" and not is_heavy and randf() < 0.28:
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.45)))
		var am_b: Node = get_node_or_null("/root/AudioManager")
		if am_b != null:
			am_b.call("play_sfx", "block", -5.0)
		BillboardVFX.spawn(get_parent(), "parry_spark", _rig.get_left_hand_world_pos(), 0.75)

	_hp = maxf(0.0, _hp - float(final_dmg))
	_hit_flash_timer = 0.16
	if _rig != null:
		_rig.set_hit_flash(1.0)

	# Floating Alagard Damage Number!
	var txt: String = "%d!" % final_dmg if (show_kind == "crit" or is_heavy) else "%d" % final_dmg
	DamageNumber.spawn(get_parent(), get_lock_point() + Vector3(0.0, 0.35, 0.0), txt, show_kind)

	# Aggro immediately + alert nearby camp allies
	if _state == State.IDLE or _state == State.PATROL or _state == State.RETURN:
		_enter_chase()
		_alert_nearby_allies()

	# Knockback & Poise break check
	var kb_mult: float = 0.38 if is_boss else (0.55 if str(_cfg.get("role", "")) == "brute" else 1.0)
	if hit_dir.length_squared() > 0.01:
		var flat_push := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
		_knockback_vel = flat_push * (7.2 if is_heavy else 4.2) * kb_mult

	_poise -= float(final_dmg) * (1.45 if is_heavy else 0.72)
	if _poise <= 0.0 and _hp > 0.0 and _state != State.STAGGER:
		_poise = _poise_max
		if not is_boss or is_heavy:
			_hide_telegraph()
			_state = State.STAGGER
			_state_timer = 0.55 if is_boss else 0.65
			_attack_hit_fired = true
			if _rig != null:
				_rig.play_action("Hurt", 0.05, 1.05)

	# Boss Phase 2 Enrage at 50% HP!
	if is_boss and _phase == 1 and _hp > 0.0 and _hp <= _max_hp * 0.50:
		_trigger_boss_phase_2()

	_update_hp_visuals()

	if _hp <= 0.0:
		_die()


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		_process_death(delta)
		return

	var player_node: Node3D = _get_player()

	# Distance sleep culling (>92m) keeps FPS high across all 12 camps & 3 boss arenas!
	_sleep_check_timer += delta
	if _sleep_check_timer >= 0.45:
		_sleep_check_timer = 0.0
		if player_node != null:
			var dist_p: float = global_position.distance_to(player_node.global_position)
			var want_sleep: bool = (dist_p > SLEEP_DISTANCE) and not _boss_hud_active
			if want_sleep != _is_sleeping:
				_is_sleeping = want_sleep
				visible = not _is_sleeping
				if _rig != null:
					_rig.set_animation_paused(_is_sleeping)
	if _is_sleeping:
		return

	# Tick visual feedback timers
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _rig != null:
			_rig.set_hit_flash(_hit_flash_timer / 0.16)
	if _stagger_vuln_timer > 0.0:
		_stagger_vuln_timer = maxf(0.0, _stagger_vuln_timer - delta)
	if _attack_cd_timer > 0.0:
		_attack_cd_timer = maxf(0.0, _attack_cd_timer - delta)
	if _poise < _poise_max and _state != State.STAGGER:
		_poise = minf(_poise_max, _poise + 8.0 * delta)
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
		_state_timer = randf_range(0.65, 1.45)
		_strafe_dir = 1.0 if randf() < 0.5 else -1.0
		return

	var dir: Vector3 = _steer_around_obstacles(to_p.normalized())
	var phase_mult: float = 1.18 if _phase >= 2 else 1.0
	var spd: float = float(_cfg.get("speed", 4.2)) * phase_mult
	velocity.x = move_toward(velocity.x, dir.x * spd, 18.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 18.0 * delta)
	_face_direction(dir, 9.5 * delta)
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

	var spd: float = float(_cfg.get("speed", 4.0)) * 0.48
	velocity.x = move_toward(velocity.x, move_v.x * spd, 14.0 * delta)
	velocity.z = move_toward(velocity.z, move_v.z * spd, 14.0 * delta)
	_face_direction(dir_p, 11.0 * delta)
	if _rig != null:
		if str(_cfg.get("role", "")) == "scout" and _attack_cd_timer > 0.4:
			_rig.travel("Block", 0.14)
		else:
			_rig.travel("Walk", 0.16)

	_state_timer -= delta
	if _state_timer <= 0.0:
		_strafe_dir = -_strafe_dir
		_state_timer = randf_range(0.7, 1.4)


func _begin_telegraph(player_node: Node3D) -> void:
	var to_p := Vector3(player_node.global_position.x - global_position.x, 0.0, player_node.global_position.z - global_position.z)
	var dist: float = to_p.length()
	var role: String = str(_cfg.get("role", "scout"))
	var p2: bool = (_phase >= 2)
	_move_cycle += 1

	# Choose signature attack per role & Boss phase!
	_active_move = "melee_light"
	_telegraph_duration = 0.34
	_telegraph_radius = 0.0
	_telegraph_pos = player_node.global_position

	if role == "archer":
		_active_move = "ranged_arrow"
		_telegraph_duration = 0.46
	elif role == "pyro":
		_active_move = "ranged_fireball"
		_telegraph_duration = 0.56
	elif role == "astral":
		_active_move = "ranged_astral"
		_telegraph_duration = 0.52
	elif role == "skirmisher":
		_active_move = "claw_lunge" if (_move_cycle % 2 == 0) else "melee_light"
		_telegraph_duration = 0.40 if _active_move == "claw_lunge" else 0.32
	elif role == "brute":
		if _move_cycle % 2 == 0:
			_active_move = "ground_slam"
			_telegraph_duration = 0.72
			_telegraph_radius = 3.8
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 2.5)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.52
	elif role == "boss_warlord":
		var pick: int = _move_cycle % 3
		if pick == 0:
			_active_move = "boss_slam"
			_telegraph_duration = 0.68 if p2 else 0.80
			_telegraph_radius = 4.8 if p2 else 4.2
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.0)
		elif pick == 1:
			_active_move = "shield_charge"
			_telegraph_duration = 0.55
			_telegraph_radius = 2.4
			_telegraph_pos = player_node.global_position
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.46
	elif role == "boss_crusher":
		var pick: int = _move_cycle % 3
		if pick == 0 or (p2 and pick == 2):
			_active_move = "boss_quake"
			_telegraph_duration = 0.72 if p2 else 0.86
			_telegraph_radius = 5.4 if p2 else 4.6
			_telegraph_pos = global_position + to_p.normalized() * minf(dist, 3.2)
		else:
			_active_move = "heavy_cleave"
			_telegraph_duration = 0.54
	elif role == "boss_cinderlord":
		var pick: int = _move_cycle % 4
		if p2 and pick == 0:
			_active_move = "boss_meteors"
			_telegraph_duration = 0.78
			_telegraph_radius = 5.2
			_telegraph_pos = player_node.global_position
		elif pick == 1:
			_active_move = "boss_lightning"
			_telegraph_duration = 0.72
			_telegraph_radius = 4.2
			_telegraph_pos = player_node.global_position
		elif pick == 2 and dist < 7.0:
			_active_move = "boss_blink_fire"
			_telegraph_duration = 0.42
			_telegraph_radius = 3.5
			_telegraph_pos = global_position
		else:
			_active_move = "boss_fire_fan"
			_telegraph_duration = 0.58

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
		var base_cd: float = float(_cfg.get("attack_cd", 1.7))
		_attack_cd_timer = base_cd * (0.76 if _phase >= 2 else 1.0) * randf_range(0.88, 1.15)
		_state = State.STRAFE
		_state_timer = randf_range(0.6, 1.2)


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
			CombatProjectile.launch(world_node, "arrow_a", origin, dir + Vector3(0.0, 0.04, 0.0), dmg, self, true)
		elif _active_move == "ranged_fireball":
			CombatProjectile.launch(world_node, "fireball", origin, dir, dmg, self, true)
		elif _active_move == "ranged_astral":
			for deg in [-4.5, 4.5]:
				CombatProjectile.launch(world_node, "arcane_bolt", origin, dir.rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.72)), self, true)
		elif _active_move == "boss_fire_fan":
			var angles: Array[float] = [-16.0, 0.0, 16.0] if _phase < 2 else [-20.0, -7.0, 7.0, 20.0]
			for deg in angles:
				CombatProjectile.launch(world_node, "fireball", origin, dir.rotated(Vector3.UP, deg_to_rad(deg)), int(round(float(dmg) * 0.88)), self, true)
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
		BillboardVFX.spawn(world_node, "star_constellation", pos + Vector3(0.0, 2.5, 0.0), 1.5)
		for k in 4:
			var ang: float = float(k) * TAU / 4.0 + randf() * 0.5
			var land_pt: Vector3 = pos + Vector3(cos(ang) * 2.2, 0.0, sin(ang) * 2.2)
			var sky_pt: Vector3 = land_pt + Vector3(cos(ang) * 1.5, 11.0 + float(k) * 2.0, sin(ang) * 1.5)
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
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = State.CHASE


func _process_return(delta: float, player_node: Node3D) -> void:
	var to_home := Vector3(camp_origin.x - global_position.x, 0.0, camp_origin.z - global_position.z)
	if to_home.length() < 1.8:
		_hp = _max_hp
		_phase = 1
		if _rig != null:
			_rig.set_enraged_glow(false)
		_update_hp_visuals()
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
			if other.is_alive() and other.global_position.distance_to(global_position) < 13.0:
				other.alert_from_pack()


func _can_aggro_player(player_node: Node3D) -> bool:
	if player_node == null or not is_instance_valid(player_node):
		return false
	if player_node.has_method("is_dead") and bool(player_node.call("is_dead")):
		return false
	if Vector2(player_node.global_position.x, player_node.global_position.z).length() < OUTPOST_SAFE_RADIUS:
		return false
	return global_position.distance_to(player_node.global_position) <= float(_cfg.get("aggro_range", 15.0))


func _should_leash(player_node: Node3D) -> bool:
	if player_node == null or not is_instance_valid(player_node):
		return true
	if player_node.has_method("is_dead") and bool(player_node.call("is_dead")):
		return true
	if Vector2(player_node.global_position.x, player_node.global_position.z).length() < OUTPOST_SAFE_RADIUS:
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
		_hp_fill_mesh.position.x = -(1.0 - ratio) * 0.56
	if _hp_bar_root != null and not is_boss and _hp < _max_hp and _hp > 0.0:
		_hp_bar_root.visible = true
	if is_boss and _boss_hud_active:
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null:
			gm.emit_signal("boss_hp_updated", _hp, _max_hp, _phase)


func _build_world_hp_bar(height_y: float) -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, height_y, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	# Dark bronze frame backing (parent _hp_bar_root aligns to active camera basis each frame!)
	var bg := MeshInstance3D.new()
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(1.22, 0.15)
	var bg_m := StandardMaterial3D.new()
	bg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_m.albedo_color = Color(0.09, 0.07, 0.06, 0.92)
	bg_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_q.material = bg_m
	bg.mesh = bg_q
	_hp_bar_root.add_child(bg)

	# Crimson HP fill bar (scales cleanly left-anchored at all 360-degree camera angles!)
	_hp_fill_mesh = MeshInstance3D.new()
	var fg_q := QuadMesh.new()
	fg_q.size = Vector2(1.12, 0.095)
	var fg_m := StandardMaterial3D.new()
	fg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_m.albedo_color = Color(0.92, 0.20, 0.18, 1.0)
	fg_m.no_depth_test = true
	fg_m.render_priority = 6
	fg_q.material = fg_m
	_hp_fill_mesh.mesh = fg_q
	_hp_fill_mesh.position = Vector3(0.0, 0.0, 0.01)
	_hp_bar_root.add_child(_hp_fill_mesh)

	_hp_name_lbl = Label3D.new()
	_hp_name_lbl.text = "Lv.%d %s" % [enemy_level, display_name]
	_hp_name_lbl.font_size = 24
	_hp_name_lbl.pixel_size = 0.0055
	_hp_name_lbl.position = Vector3(0.0, 0.19, 0.0)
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
