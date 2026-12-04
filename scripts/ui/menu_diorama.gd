extends Node3D
## Scenic 3D Stylized Nature clearing backdrop for the Main Menu.
## Showcases Stylized Nature MegaKit, KayKit Runeblade landmark, Fantasy Props camp,
## Day/Golden-Hour Sky Shader with drifting clouds, warm campfire flicker, and slow camera drift.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var camera_rig: Node3D = $CameraRig
@onready var props_root: Node3D = $PropsRoot
@onready var camp_light: OmniLight3D = $CampLight

var _sky_mat: ShaderMaterial = null
var _time: float = 0.0
var _base_cam_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_base_cam_pos = camera.position
	_setup_sky_shader()
	_build_nature_clearing()
	_setup_ambient_spores()


func _process(delta: float) -> void:
	_time += delta
	# Subtle cinematic camera breathing & gentle parallax
	camera_rig.rotation.y = sin(_time * 0.16) * 0.08
	camera.position.y = _base_cam_pos.y + sin(_time * 0.45) * 0.09
	# Warm flickering campfire/torch light
	camp_light.light_energy = 2.3 + sin(_time * 7.5) * 0.25 + sin(_time * 13.0) * 0.12


func _setup_sky_shader() -> void:
	var shader_path: String = "res://assets/shaders/sky/shader/main.gdshader"
	if not ResourceLoader.exists(shader_path):
		return
	var sky_shader: Shader = load(shader_path) as Shader
	if sky_shader == null:
		return

	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sky_shader
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_01.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_01", load("res://assets/shaders/sky/textures/clouds/clouds_01.tres"))
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_03.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_02", load("res://assets/shaders/sky/textures/clouds/clouds_03.tres"))
	_sky_mat.set_shader_parameter("day_night_mix", 0.22) # Scenic golden-hour sky
	_sky_mat.set_shader_parameter("cloud_density", 0.85)
	_sky_mat.set_shader_parameter("wind_speed", Vector2(0.05, 0.025))
	_sky_mat.set_shader_parameter("cloud_color", Color(1.0, 0.86, 0.72, 1.0))

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	world_env.environment.background_mode = Environment.BG_SKY
	world_env.environment.sky = sky


func _build_nature_clearing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# Winding stone path curving right through the meadow focal point
	var path_points: Array[Vector3] = [
		Vector3(-1.2, 0.03, 5.5),
		Vector3(-0.3, 0.03, 3.2),
		Vector3(0.8, 0.03, 1.0),
		Vector3(2.1, 0.03, -1.3),
		Vector3(2.8, 0.03, -3.8),
		Vector3(2.2, 0.03, -6.5),
		Vector3(1.1, 0.03, -9.2),
	]
	for idx in path_points.size():
		var pt: Vector3 = path_points[idx]
		var model: String = "res://assets/models/nature/RockPath_Round_Wide.gltf" if idx % 2 == 0 else "res://assets/models/nature/RockPath_Square_Wide.gltf"
		_place(model, pt, rng.randf_range(-18.0, 18.0), Vector3(1.35, 1.0, 1.35))

	# Focal Landmark: Mossy Boulder + Ancient Runeblade + Campfire Lantern on the right side
	# (Leaves left/center open for the Main Menu UI!)
	_place("res://assets/models/nature/Rock_Medium_1.gltf", Vector3(3.1, -0.1, -1.4), 25.0, Vector3(1.5, 1.35, 1.5))
	_place("res://assets/models/nature/Rock_Medium_2.gltf", Vector3(4.3, -0.15, -0.6), -40.0, Vector3(1.1, 0.9, 1.1))
	_place("res://assets/models/nature/Mushroom_Laetiporus.gltf", Vector3(2.5, 0.0, -0.6), 45.0, Vector3(1.1, 1.1, 1.1))

	# Sword planted dramatically into the mossy boulder
	var blade: Node3D = _place("res://assets/models/weapons/sword_E.gltf", Vector3(3.05, 1.65, -1.35), 20.0, Vector3(1.55, 1.55, 1.55))
	if blade != null:
		blade.rotation_degrees.x = 172.0
		blade.rotation_degrees.z = -12.0

	# Adventurer's Camp Props beside the rock
	_place("res://assets/models/props/Torch_Metal.gltf", Vector3(1.4, 0.0, -1.6), 0.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/props/Shield_Wooden.gltf", Vector3(3.85, 0.35, -0.2), -55.0, Vector3(1.15, 1.15, 1.15))
	_place("res://assets/models/props/Bag.gltf", Vector3(2.35, 0.0, 0.25), 35.0, Vector3(1.1, 1.1, 1.1))
	_place("res://assets/models/props/Barrel.gltf", Vector3(4.9, 0.0, -2.5), 10.0, Vector3(1.05, 1.05, 1.05))
	_place("res://assets/models/props/Bench.gltf", Vector3(0.4, 0.0, -2.5), 32.0, Vector3(1.0, 1.0, 1.0))

	# Framed Stylized Nature Forest Ring (CommonTrees, Pines, and distant TwistedTrees)
	var trees: Array = [
		["CommonTree_1.gltf", Vector3(-6.5, 0.0, -3.0), 1.25],
		["CommonTree_3.gltf", Vector3(-4.2, 0.0, -9.5), 1.35],
		["Pine_1.gltf", Vector3(-9.5, 0.0, -8.0), 1.4],
		["Pine_3.gltf", Vector3(-1.5, 0.0, -14.0), 1.45],
		["CommonTree_2.gltf", Vector3(7.5, 0.0, -4.5), 1.3],
		["Pine_2.gltf", Vector3(9.0, 0.0, -10.0), 1.5],
		["CommonTree_4.gltf", Vector3(4.8, 0.0, -13.5), 1.3],
		["TwistedTree_1.gltf", Vector3(-7.0, 0.0, -18.5), 1.6],
		["TwistedTree_3.gltf", Vector3(2.5, 0.0, -21.0), 1.7],
		["DeadTree_2.gltf", Vector3(8.5, 0.0, -19.5), 1.45],
		["Pine_4.gltf", Vector3(-13.0, 0.0, -14.5), 1.6],
		["Pine_5.gltf", Vector3(12.5, 0.0, -14.0), 1.55],
	]
	for t in trees:
		var t_path: String = "res://assets/models/nature/" + str(t[0])
		var t_pos: Vector3 = t[1] as Vector3
		var t_scale: float = float(t[2])
		_place(t_path, t_pos, rng.randf_range(0.0, 360.0), Vector3(t_scale, t_scale, t_scale))

	# Dense Ground Foliage (Bushes, Ferns, Clovers, Flowers, Grass, Mushrooms, Pebbles)
	var foliage_models: Array[String] = [
		"res://assets/models/nature/Bush_Common.gltf",
		"res://assets/models/nature/Bush_Common_Flowers.gltf",
		"res://assets/models/nature/Fern_1.gltf",
		"res://assets/models/nature/Clover_1.gltf",
		"res://assets/models/nature/Clover_2.gltf",
		"res://assets/models/nature/Flower_3_Group.gltf",
		"res://assets/models/nature/Flower_4_Group.gltf",
		"res://assets/models/nature/Grass_Common_Tall.gltf",
		"res://assets/models/nature/Grass_Wispy_Tall.gltf",
		"res://assets/models/nature/Mushroom_Common.gltf",
		"res://assets/models/nature/Pebble_Round_2.gltf",
		"res://assets/models/nature/Plant_1.gltf",
	]
	for i in 95:
		var pos := Vector3(rng.randf_range(-13.0, 13.0), 0.0, rng.randf_range(-18.0, 5.5))
		# Keep camera lens area clear
		if pos.distance_to(Vector3(0.0, 0.0, 7.5)) < 4.5:
			continue
		var f_path: String = foliage_models[i % foliage_models.size()]
		var sc: float = rng.randf_range(0.85, 1.4)
		_place(f_path, pos, rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc))


func _setup_ambient_spores() -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 48
	particles.lifetime = 5.5
	particles.position = Vector3(1.5, 2.2, -3.5)

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(10.0, 2.5, 9.0)
	proc.direction = Vector3(0.25, 0.35, 0.1)
	proc.spread = 35.0
	proc.initial_velocity_min = 0.25
	proc.initial_velocity_max = 0.65
	proc.gravity = Vector3(0.0, 0.05, 0.0)
	proc.scale_min = 0.6
	proc.scale_max = 1.3
	particles.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.88, 0.45, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.35)
	mat.emission_energy_multiplier = 2.2
	quad.material = mat
	particles.draw_pass_1 = quad

	add_child(particles)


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
