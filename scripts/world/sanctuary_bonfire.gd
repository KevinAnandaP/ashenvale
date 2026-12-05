class_name SanctuaryBonfire
extends Node3D
## Souls-like Sanctuary Bonfire placed in Ashenvale Outpost & Roadside Rest Stops.
## Interacting restores full HP/Stamina/Mana, refills Estus-style Crimson Flasks (5/5), and auto-saves!

var fire_name: String = "Sanctuary Fire"
var _light: OmniLight3D = null
var _flame: BillboardVFX = null
var _player_ref: Node3D = null
var _vis_timer: float = 0.0
var _is_near: bool = true
var _time: float = 0.0
var _rest_cd: float = 0.0


func configure(p_name: String) -> void:
	fire_name = p_name


func _ready() -> void:
	add_to_group("interactables")
	_build_bonfire_visuals()


func _build_bonfire_visuals() -> void:
	# Circular stone hearth ring + iron cauldron ember bowl + rising animated pixel flame!
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.36, 0.34, 0.32)
	stone_mat.roughness = 0.90
	for k in 8:
		var ang: float = float(k) * TAU / 8.0
		var rock := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.24
		sp.height = 0.28
		sp.material = stone_mat
		rock.mesh = sp
		rock.position = Vector3(cos(ang) * 0.62, 0.10, sin(ang) * 0.62)
		rock.scale = Vector3(1.15, 0.72, 0.95)
		rock.rotation.y = ang
		add_child(rock)

	# Glowing ember coal bed
	var coals := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.48
	cyl.bottom_radius = 0.52
	cyl.height = 0.14
	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(0.95, 0.38, 0.08)
	coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.42, 0.08)
	coal_mat.emission_energy_multiplier = 3.2
	cyl.material = coal_mat
	coals.mesh = cyl
	coals.position = Vector3(0.0, 0.08, 0.0)
	add_child(coals)

	# Planted Ceremonial Iron Sword blade sticking upright from the bonfire embers (iconic Souls touch!)
	var sword_path := "res://assets/models/weapons/sword_B.gltf"
	if ResourceLoader.exists(sword_path):
		var pk: PackedScene = load(sword_path) as PackedScene
		if pk != null:
			var sw: Node3D = pk.instantiate() as Node3D
			sw.position = Vector3(0.0, 1.02, 0.0)
			sw.rotation_degrees = Vector3(172.0, 25.0, 8.0)
			sw.scale = Vector3(0.92, 0.92, 0.92)
			add_child(sw)

	# Looping animated pixel fire VFX (spawn_light=false because bonfire already has its own distance-faded OmniLight3D!)
	_flame = BillboardVFX.new()
	add_child(_flame)
	_flame.position = Vector3(0.0, 0.55, 0.0)
	_flame.setup("fire_flame", 1.25, 99999.0, false)
	_vis_timer = randf_range(0.05, 0.55)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.95, 0.0)
	_light.light_color = Color(1.0, 0.64, 0.24)
	_light.light_energy = 2.8
	_light.omni_range = 10.5
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 32.0
	_light.distance_fade_length = 16.0
	add_child(_light)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.72
	csh.height = 0.75
	col.shape = csh
	col.position = Vector3(0.0, 0.36, 0.0)
	body.add_child(col)
	add_child(body)


func _process(delta: float) -> void:
	if _rest_cd > 0.0:
		_rest_cd = maxf(0.0, _rest_cd - delta)
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.55
		if not is_instance_valid(_player_ref):
			var tree: SceneTree = get_tree()
			if tree != null:
				var p: Node = tree.get_first_node_in_group("player")
				if p is Node3D:
					_player_ref = p as Node3D
		if is_instance_valid(_player_ref):
			var near_now: bool = global_position.distance_squared_to(_player_ref.global_position) < 2704.0 # 52m
			if near_now != _is_near:
				_is_near = near_now
				if _light != null:
					_light.visible = _is_near
				if _flame != null and is_instance_valid(_flame):
					_flame.visible = _is_near
					_flame.set_process(_is_near)
	if not _is_near:
		return
	_time += delta
	if _light != null:
		_light.light_energy = 2.6 + sin(_time * 6.5) * 0.32 + cos(_time * 11.2) * 0.14


func can_interact() -> bool:
	return _rest_cd <= 0.0


func get_interact_prompt() -> String:
	return "Rest at %s (Refill Flasks & Save)" % fire_name


func interact(player_node: Node) -> void:
	if _rest_cd > 0.0:
		return
	_rest_cd = 1.6
	var gm: Node = get_node_or_null("/root/GameManager")
	var sm: Node = get_node_or_null("/root/SaveManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	if gm != null:
		gm.call("rest_at_bonfire")
		gm.emit_signal("tutorial_event", "flask_or_rest")
		var max_f: int = int(gm.get("max_potions"))
		gm.call("notify", "Rested at %s — Vitals & Crimson Flasks (%d/%d) restored! Game saved." % [fire_name, max_f, max_f])
	if sm != null:
		sm.call("save_game")
	if am != null:
		am.call("play_sfx", "heal", -2.5)
		am.call("play_sfx", "buff_aura", -5.0)
	var parent: Node = get_parent()
	if parent != null:
		BillboardVFX.spawn(parent, "sanctuary_ring", global_position + Vector3(0.0, 0.55, 0.0), 1.55)
	if player_node is Node3D and is_instance_valid(player_node):
		var p3: Node3D = player_node as Node3D
		BillboardVFX.spawn(parent, "spell_mend", p3.global_position + Vector3(0.0, 1.15, 0.0), 1.25)
		DamageNumber.spawn(parent, p3.global_position + Vector3(0.0, 2.05, 0.0), "FLASKS REFILLED!", "heal")
