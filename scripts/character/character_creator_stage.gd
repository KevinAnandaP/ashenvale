extends Node3D
## 3D Stylized Nature preview stage for the Character Creator.
## Hosts the live ModularCharacterRig on a mossy stone glade pedestal with turntable drag & zoom.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var hero_turntable: Node3D = $HeroTurntable
@onready var hero_rig: ModularCharacterRig = $HeroTurntable/ModularCharacterRig
@onready var camera: Camera3D = $Camera3D
@onready var props_root: Node3D = $PropsRoot

var _target_yaw: float = 0.25 # Slight heroic 3/4 angle facing camera
var _target_cam_pos: Vector3 = Vector3(0.0, 1.38, 3.25)
var _target_look_y: float = 1.05
var _is_closeup: bool = false


func _ready() -> void:
	hero_turntable.rotation.y = _target_yaw
	_setup_sky()
	_build_glade_stage()


func _process(delta: float) -> void:
	hero_turntable.rotation.y = lerp_angle(hero_turntable.rotation.y, _target_yaw, 10.0 * delta)
	camera.position = camera.position.lerp(_target_cam_pos, 7.0 * delta)
	camera.look_at(Vector3(0.0, _target_look_y, 0.0), Vector3.UP)


func rotate_hero(delta_yaw: float) -> void:
	_target_yaw += delta_yaw


func toggle_closeup() -> bool:
	_is_closeup = not _is_closeup
	if _is_closeup:
		_target_cam_pos = Vector3(0.0, 1.62, 1.45)
		_target_look_y = 1.56
	else:
		_target_cam_pos = Vector3(0.0, 1.38, 3.25)
		_target_look_y = 1.05
	return _is_closeup


func update_hero(profile: Dictionary, weapon_id: String, offhand_id: String) -> void:
	hero_rig.apply_profile(profile, weapon_id, offhand_id)


func preview_locomotion(speed: float) -> void:
	hero_rig.travel("Locomotion")
	hero_rig.set_locomotion_speed(speed)


func preview_action(state_name: String) -> void:
	hero_rig.set_locomotion_speed(0.0)
	hero_rig.play_action(state_name)


func _setup_sky() -> void:
	var shader_path: String = "res://assets/shaders/sky/shader/main.gdshader"
	if not ResourceLoader.exists(shader_path):
		return
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path) as Shader
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_01.tres"):
		mat.set_shader_parameter("cloud_tex_01", load("res://assets/shaders/sky/textures/clouds/clouds_01.tres"))
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_04.tres"):
		mat.set_shader_parameter("cloud_tex_02", load("res://assets/shaders/sky/textures/clouds/clouds_04.tres"))
	mat.set_shader_parameter("sky_day", Color(0.20, 0.60, 0.90, 1.0))
	mat.set_shader_parameter("horizon_day", Color(0.92, 0.90, 0.78, 1.0))
	mat.set_shader_parameter("day_night_mix", 0.58)
	mat.set_shader_parameter("cloud_density", 0.7)
	mat.set_shader_parameter("wind_speed", Vector2(0.04, 0.02))

	var sky := Sky.new()
	sky.sky_material = mat
	world_env.environment.background_mode = Environment.BG_SKY
	world_env.environment.sky = sky


func _build_glade_stage() -> void:
	# Mossy stone pedestal under the hero's feet
	_place("res://assets/models/nature/RockPath_Round_Wide.gltf", Vector3(0.0, -0.04, 0.0), 15.0, Vector3(1.55, 1.0, 1.55))
	_place("res://assets/models/nature/Pebble_Round_1.gltf", Vector3(-1.2, 0.0, 0.7), 30.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/nature/Pebble_Round_3.gltf", Vector3(1.1, 0.0, 0.8), -40.0, Vector3(1.1, 1.1, 1.1))

	# Framed Stylized Nature backdrop behind the hero
	_place("res://assets/models/nature/Rock_Medium_1.gltf", Vector3(-3.2, -0.2, -3.5), 40.0, Vector3(1.8, 1.7, 1.8))
	_place("res://assets/models/nature/Rock_Medium_2.gltf", Vector3(3.4, -0.2, -3.8), -30.0, Vector3(1.7, 1.5, 1.7))
	_place("res://assets/models/nature/CommonTree_1.gltf", Vector3(-4.2, -0.1, -5.2), 20.0, Vector3(1.25, 1.25, 1.25))
	_place("res://assets/models/nature/Pine_2.gltf", Vector3(4.5, -0.1, -5.8), 110.0, Vector3(1.3, 1.3, 1.3))
	_place("res://assets/models/nature/CommonTree_3.gltf", Vector3(0.4, -0.1, -8.5), 75.0, Vector3(1.35, 1.35, 1.35))
	_place("res://assets/models/nature/Bush_Common_Flowers.gltf", Vector3(-2.2, 0.0, -2.0), 15.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/nature/Bush_Common.gltf", Vector3(2.3, 0.0, -2.2), -20.0, Vector3(1.15, 1.15, 1.15))
	_place("res://assets/models/nature/Fern_1.gltf", Vector3(-1.8, 0.0, -0.9), 45.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/nature/Flower_3_Group.gltf", Vector3(1.7, 0.0, -0.8), 10.0, Vector3(1.2, 1.2, 1.2))
	_place("res://assets/models/nature/Grass_Common_Tall.gltf", Vector3(-1.5, 0.0, -1.6), 0.0, Vector3(1.3, 1.3, 1.3))
	_place("res://assets/models/nature/Grass_Common_Tall.gltf", Vector3(1.6, 0.0, -1.8), 80.0, Vector3(1.3, 1.3, 1.3))
	_place("res://assets/models/nature/Mushroom_Common.gltf", Vector3(-1.4, 0.0, 0.1), 25.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/props/Torch_Metal.gltf", Vector3(2.0, 0.0, -1.4), 0.0, Vector3(1.0, 1.0, 1.0))


func _place(path: String, pos: Vector3, yaw_deg: float, sc: Vector3) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	props_root.add_child(inst)
	return inst
