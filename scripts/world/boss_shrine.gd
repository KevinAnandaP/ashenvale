class_name BossShrine
extends Node3D
## Interactive Boss Rematch Shrine placed in each of the 3 Biome Boss Arenas.
## Dormant while the Boss is alive; once permanently defeated, lights up in arcane resonance
## so the hero can press [E] anytime to re-challenge the Boss for fun & bonus loot!

var boss_id: String = "boss_thornhide"
var boss_arch_id: String = "boss_thornhide"
var boss_display_name: String = "Thornhide"
var spawn_pos := Vector3.ZERO
var terrain_ref: StylizedTerrain = null

var _active_boss: EnemyBase = null
var _beacon_light: OmniLight3D = null
var _crystal: MeshInstance3D = null
var _crystal_mat: StandardMaterial3D = null
var _shrine_active: bool = false
var _time: float = 0.0


func configure(
	p_boss_id: String,
	p_arch_id: String,
	p_display_name: String,
	p_spawn_pos: Vector3,
	p_terrain: StylizedTerrain
) -> void:
	boss_id = p_boss_id
	boss_arch_id = p_arch_id
	boss_display_name = p_display_name
	spawn_pos = p_spawn_pos
	terrain_ref = p_terrain


func _ready() -> void:
	add_to_group("interactables")
	_build_shrine_visuals()

	# Spawn boss initially ONLY if not already permanently defeated on this save!
	var gm: Node = get_node_or_null("/root/GameManager")
	var already_cleared: bool = gm != null and bool(gm.call("is_boss_defeated", boss_id))
	if already_cleared:
		_set_shrine_active(true)
	else:
		call_deferred("_spawn_boss")


func _build_shrine_visuals() -> void:
	# Carved stone pedestal + floating glowing arcane prism + solid collider
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.48
	cyl.bottom_radius = 0.68
	cyl.height = 1.05
	cyl.radial_segments = 8
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.32, 0.30, 0.34)
	pmat.roughness = 0.88
	cyl.material = pmat
	ped.mesh = cyl
	ped.position = Vector3(0.0, 0.52, 0.0)
	add_child(ped)

	_crystal = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.42, 0.62, 0.42)
	_crystal_mat = StandardMaterial3D.new()
	_crystal_mat.albedo_color = Color(0.76, 0.54, 1.0)
	_crystal_mat.emission_enabled = true
	_crystal_mat.emission = Color(0.72, 0.42, 1.0)
	_crystal_mat.emission_energy_multiplier = 2.6
	_crystal_mat.roughness = 0.22
	prism.material = _crystal_mat
	_crystal.mesh = prism
	_crystal.position = Vector3(0.0, 1.55, 0.0)
	add_child(_crystal)

	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(0.0, 1.65, 0.0)
	_beacon_light.light_color = Color(0.78, 0.52, 1.0)
	_beacon_light.light_energy = 2.0
	_beacon_light.omni_range = 8.0
	_beacon_light.shadow_enabled = false
	_beacon_light.distance_fade_enabled = true
	_beacon_light.distance_fade_begin = 30.0
	_beacon_light.distance_fade_length = 16.0
	add_child(_beacon_light)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.2, 1.1)
	col.shape = box
	col.position = Vector3(0.0, 0.6, 0.0)
	body.add_child(col)
	add_child(body)


func _process(delta: float) -> void:
	_time += delta
	if _crystal != null:
		_crystal.rotation.y += delta * (1.8 if _shrine_active else 0.4)
		_crystal.position.y = 1.55 + sin(_time * 2.8) * (0.12 if _shrine_active else 0.03)


func _set_shrine_active(active: bool) -> void:
	_shrine_active = active
	if _crystal_mat != null:
		_crystal_mat.emission_energy_multiplier = 2.8 if active else 0.35
		_crystal_mat.albedo_color = Color(0.82, 0.56, 1.0) if active else Color(0.32, 0.28, 0.36)
	if _beacon_light != null:
		_beacon_light.visible = active


func can_interact() -> bool:
	return _shrine_active and (_active_boss == null or not is_instance_valid(_active_boss))


func get_interact_prompt() -> String:
	return "Re-Challenge %s (Refills Flasks)" % boss_display_name


func interact(_player: Node) -> void:
	if not can_interact():
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "buff_aura", -2.5)
		am.call("play_sfx", "electric_hit", -4.0)
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call("rest_at_bonfire")
		gm.call("notify", "Flasks refilled! Rematch Summoned: %s rises again!" % boss_display_name)
	BillboardVFX.spawn(get_parent(), "sanctuary_ring", spawn_pos + Vector3(0.0, 1.3, 0.0), 1.8)
	BillboardVFX.spawn(get_parent(), "lightning_strike", spawn_pos + Vector3(0.0, 2.0, 0.0), 1.5)
	_spawn_boss()


func _spawn_boss() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	_set_shrine_active(false)
	var boss := EnemyBase.new()
	boss.configure(boss_arch_id, spawn_pos, terrain_ref, false)
	parent.add_child(boss)
	boss.global_position = spawn_pos
	boss.enemy_died.connect(_on_boss_died)
	_active_boss = boss


func _on_boss_died(_enemy: EnemyBase) -> void:
	_active_boss = null
	_set_shrine_active(true)
