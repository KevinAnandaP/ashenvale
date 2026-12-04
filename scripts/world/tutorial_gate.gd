class_name TutorialGate
extends Node3D
## Glowing North Departure Gate in the Flat Training Grounds.
## Interacting steps the hero cleanly into the 1,280m Ashenvale Open World!

const OPEN_WORLD_SCENE := "res://scenes/world/open_world.tscn"
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

var all_steps_done: bool = false
var _activated: bool = false
var _ring_mesh: MeshInstance3D = null
var _light: OmniLight3D = null
var _label: Label3D = null
var _time: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	_build_visuals()


func _build_visuals() -> void:
	var arch_path := "res://assets/models/village/Wall_Arch.gltf"
	if ResourceLoader.exists(arch_path):
		var pk: PackedScene = load(arch_path) as PackedScene
		if pk != null:
			var arch: Node3D = pk.instantiate() as Node3D
			arch.scale = Vector3(2.2, 2.2, 2.2)
			add_child(arch)

	for sx in [-3.1, 3.1]:
		var banner_path := "res://assets/models/props/Banner_1.gltf"
		if ResourceLoader.exists(banner_path):
			var bpk: PackedScene = load(banner_path) as PackedScene
			if bpk != null:
				var ban: Node3D = bpk.instantiate() as Node3D
				ban.position = Vector3(sx, 0.0, 1.0)
				ban.scale = Vector3(1.25, 1.25, 1.25)
				add_child(ban)

	# Luminous portal torus inside the archway
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.40
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.90, 1.0, 0.85)
	rmat.emission_enabled = true
	rmat.emission = Color(0.45, 0.92, 1.0)
	rmat.emission_energy_multiplier = 2.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = rmat
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0.0, 2.15, 0.0)
	_ring_mesh.rotation_degrees.x = 90.0
	add_child(_ring_mesh)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 2.2, 0.8)
	_light.light_color = Color(0.55, 0.92, 1.0)
	_light.light_energy = 2.4
	_light.omni_range = 11.0
	_light.shadow_enabled = false
	add_child(_light)

	_label = Label3D.new()
	_label.text = "ASHENVALE GATE\n<Enter Main Open World>"
	_label.position = Vector3(0.0, 4.4, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(0.86, 0.96, 1.0, 0.96)
	_label.outline_modulate = Color(0.05, 0.05, 0.08, 1.0)
	_label.outline_size = 9
	_label.font_size = 28
	_label.pixel_size = 0.008
	if ResourceLoader.exists(ALAGARD_PATH):
		_label.font = load(ALAGARD_PATH) as Font
	add_child(_label)


func set_training_complete(done: bool) -> void:
	all_steps_done = done
	if _ring_mesh != null and _ring_mesh.mesh != null:
		var mat: StandardMaterial3D = _ring_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(1.0, 0.88, 0.36, 0.92) if done else Color(0.45, 0.90, 1.0, 0.85)
			mat.emission = Color(1.0, 0.86, 0.32) if done else Color(0.45, 0.92, 1.0)
			mat.emission_energy_multiplier = 3.8 if done else 2.6
	if _light != null:
		_light.light_color = Color(1.0, 0.86, 0.36) if done else Color(0.55, 0.92, 1.0)
		_light.light_energy = 3.6 if done else 2.4
	if _label != null:
		_label.text = "TRAINING COMPLETE!\n<Step Into Ashenvale>" if done else "ASHENVALE GATE\n<Enter Main Open World>"
		_label.modulate = Color(1.0, 0.92, 0.48) if done else Color(0.86, 0.96, 1.0)


func _process(delta: float) -> void:
	_time += delta
	if _ring_mesh != null:
		_ring_mesh.rotation.z += delta * (1.8 if all_steps_done else 0.9)
		_ring_mesh.position.y = 2.15 + sin(_time * 2.4) * 0.12


func can_interact() -> bool:
	return not _activated


func get_interact_prompt() -> String:
	if all_steps_done:
		return "Training Complete! Enter Ashenvale Open World"
	return "Enter Ashenvale Open World (Skip Remaining Tutorial)"


func interact(_player_node: Node) -> void:
	if _activated:
		return
	_activated = true
	var gm: Node = get_node_or_null("/root/GameManager")
	var sm: Node = get_node_or_null("/root/SaveManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	var st: Node = get_node_or_null("/root/SceneTransition")
	if am != null:
		am.call("play_sfx", "level_up", -3.0)
	if gm != null:
		gm.set("tutorial_completed", true)
		gm.call("restore_full_vitals")
		gm.call("notify", "Welcome to the Open World of Ashenvale!")
	if sm != null:
		sm.call("save_game")
	if st != null:
		st.call("change_scene", OPEN_WORLD_SCENE, 0.55)
