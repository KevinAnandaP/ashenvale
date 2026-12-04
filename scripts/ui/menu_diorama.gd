extends Node3D
## Scenic 3D Stylized Nature hillside backdrop for the Main Menu.
## Matches the vibrant BotW/Ghibli look of the Stylized Nature MegaKit reference renders:
## sculpted rolling green & autumn hills, giant mossy cliff outcrops, winding dirt trail,
## dense MultiMesh grass carpets, orange autumn + emerald green trees, bright sky, and gentle breeze.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var camera_rig: Node3D = $CameraRig
@onready var props_root: Node3D = $PropsRoot
@onready var camp_light: OmniLight3D = $CampLight

var _terrain: StylizedTerrain = null
var _sky_mat: ShaderMaterial = null
var _time: float = 0.0
var _base_cam_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_base_cam_pos = camera.position
	_setup_sky_shader()
	_build_sculpted_terrain()
	_build_landscape_landmarks()
	_scatter_dense_foliage()
	_setup_sun_motes()


func _process(delta: float) -> void:
	_time += delta
	camera_rig.rotation.y = sin(_time * 0.14) * 0.065
	camera.position.y = _base_cam_pos.y + sin(_time * 0.42) * 0.08
	camp_light.light_energy = 1.6 + sin(_time * 6.5) * 0.18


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
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_02.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_02", load("res://assets/shaders/sky/textures/clouds/clouds_02.tres"))
	# Bright, sunlit cerulean sky with soft warm horizon (matching Reference Images 2 & 3!)
	_sky_mat.set_shader_parameter("sky_day", Color(0.18, 0.62, 0.94, 1.0))
	_sky_mat.set_shader_parameter("horizon_day", Color(0.86, 0.95, 0.97, 1.0))
	_sky_mat.set_shader_parameter("day_night_mix", 0.88)
	_sky_mat.set_shader_parameter("cloud_density", 0.72)
	_sky_mat.set_shader_parameter("wind_speed", Vector2(0.045, 0.02))
	_sky_mat.set_shader_parameter("cloud_color", Color(1.0, 0.99, 0.96, 1.0))

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	world_env.environment.background_mode = Environment.BG_SKY
	world_env.environment.sky = sky


func _build_sculpted_terrain() -> void:
	_terrain = StylizedTerrain.new()
	_terrain.name = "SculptedMeadow"
	_terrain.terrain_size = Vector2(180.0, 180.0)
	_terrain.chunk_grid = Vector2i(2, 2)
	_terrain.subdivisions_per_chunk = 56
	_terrain.hill_amplitude = 4.2
	_terrain.generate_collision = false
	_terrain.configure_noise(2026)
	add_child(_terrain)
	_terrain.build_terrain()

	# Align camera rig gently above the sculpted trail
	var cam_ground: float = _terrain.get_height(0.5, 8.5)
	camera_rig.position = Vector3(0.4, cam_ground, -2.5)


func _build_landscape_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040

	# --- Giant Mossy Cliff Outcrops framing the left-mid skyline (like Reference Image 2!) ---
	var cliff_clusters: Array = [
		["Rock_Medium_1.gltf", Vector3(-11.5, -0.8, -13.0), 25.0, Vector3(4.8, 5.2, 4.4)],
		["Rock_Medium_2.gltf", Vector3(-7.8, -0.6, -15.5), 110.0, Vector3(4.2, 4.5, 3.8)],
		["Rock_Medium_3.gltf", Vector3(-14.5, -0.5, -9.5), -35.0, Vector3(3.8, 3.6, 3.6)],
		["Rock_Medium_1.gltf", Vector3(13.5, -0.6, -16.5), 160.0, Vector3(4.4, 4.2, 4.0)],
		["Rock_Medium_2.gltf", Vector3(16.5, -0.5, -11.0), 40.0, Vector3(3.2, 2.8, 3.2)],
	]
	for c in cliff_clusters:
		var pos: Vector3 = c[1] as Vector3
		pos.y += _terrain.get_height(pos.x, pos.z)
		_place("res://assets/models/nature/" + str(c[0]), pos, float(c[2]), c[3] as Vector3)

	# --- Stepping stones along the winding sculpted dirt path ---
	for i in range(-4, 14):
		var z: float = 5.0 - float(i) * 2.1
		var x: float = _terrain.get_trail_center_x(z) + rng.randf_range(-0.65, 0.65)
		var y: float = _terrain.get_height(x, z) + 0.03
		var model: String = "RockPath_Round_Small_%d.gltf" % ((i % 3) + 1)
		_place("res://assets/models/nature/" + model, Vector3(x, y, z), rng.randf_range(0.0, 360.0), Vector3(1.15, 1.0, 1.15))

	# --- Focal Landmark beside the path (Mossy Boulder + Planted Runeblade + Warm Lantern) ---
	var rock_pos := Vector3(3.6, _terrain.get_height(3.6, -2.0) - 0.15, -2.0)
	_place("res://assets/models/nature/Rock_Medium_1.gltf", rock_pos, 18.0, Vector3(1.55, 1.4, 1.55))
	_place("res://assets/models/nature/Mushroom_Laetiporus.gltf", rock_pos + Vector3(-0.7, 0.25, 0.65), 40.0, Vector3(1.2, 1.2, 1.2))
	var blade: Node3D = _place("res://assets/models/weapons/sword_E.gltf", rock_pos + Vector3(0.0, 1.65, 0.05), 25.0, Vector3(1.55, 1.55, 1.55))
	if blade != null:
		blade.rotation_degrees.x = 172.0
		blade.rotation_degrees.z = -10.0

	var torch_x: float = 1.9
	var torch_z: float = -2.2
	var torch_y: float = _terrain.get_height(torch_x, torch_z)
	_place("res://assets/models/props/Torch_Metal.gltf", Vector3(torch_x, torch_y, torch_z), 0.0, Vector3(1.05, 1.05, 1.05))
	camp_light.position = Vector3(torch_x, torch_y + 1.9, torch_z)

	# --- Lush Green Trees (Left & Mid Valley, like Reference Image 3!) ---
	var green_trees: Array = [
		["Pine_1.gltf", Vector3(-6.2, 0.0, -3.5), 1.35],
		["CommonTree_1.gltf", Vector3(-4.6, 0.0, -7.8), 1.3],
		["Pine_2.gltf", Vector3(-9.0, 0.0, -7.2), 1.5],
		["CommonTree_3.gltf", Vector3(-3.4, 0.0, -13.5), 1.4],
		["Pine_3.gltf", Vector3(-8.5, 0.0, -17.5), 1.65],
		["CommonTree_2.gltf", Vector3(-1.2, 0.0, -19.5), 1.45],
		["Pine_4.gltf", Vector3(-12.5, 0.0, -4.5), 1.55],
	]
	for t in green_trees:
		var pos: Vector3 = t[1] as Vector3
		pos.y = _terrain.get_height(pos.x, pos.z) - 0.15
		var sc: float = float(t[2])
		var inst: Node3D = _place("res://assets/models/nature/" + str(t[0]), pos, rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc))
		_tint_foliage(inst, Color(0.72, 1.0, 0.36))

	# --- Vibrant Autumn Orange/Amber Trees on the Right Ridge (like Reference Image 2!) ---
	var autumn_trees: Array = [
		["CommonTree_2.gltf", Vector3(6.8, 0.0, -1.8), 1.3],
		["CommonTree_4.gltf", Vector3(9.4, 0.0, -5.8), 1.45],
		["CommonTree_1.gltf", Vector3(5.6, 0.0, -9.2), 1.35],
		["TwistedTree_2.gltf", Vector3(11.2, 0.0, -10.5), 1.45],
		["CommonTree_5.gltf", Vector3(7.4, 0.0, -14.8), 1.5],
		["CommonTree_3.gltf", Vector3(3.4, 0.0, -16.8), 1.35],
		["TwistedTree_1.gltf", Vector3(13.0, 0.0, -2.5), 1.35],
	]
	for t in autumn_trees:
		var pos: Vector3 = t[1] as Vector3
		pos.y = _terrain.get_height(pos.x, pos.z) - 0.15
		var sc: float = float(t[2])
		var inst: Node3D = _place("res://assets/models/nature/" + str(t[0]), pos, rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc))
		_tint_foliage(inst, Color(1.0, 0.52, 0.16))

	# --- Foreground Bushes, Ferns, Rocks, and Mushrooms ---
	var accents: Array[String] = [
		"Bush_Common_Flowers.gltf",
		"Bush_Common.gltf",
		"Fern_1.gltf",
		"Mushroom_Common.gltf",
		"Rock_Medium_3.gltf",
		"Plant_1_Big.gltf",
	]
	for i in 48:
		var x: float = rng.randf_range(-13.5, 13.5)
		var z: float = rng.randf_range(-18.0, 5.0)
		if _terrain.get_trail_mask(x, z, 2.6) > 0.35:
			continue
		if Vector2(x, z).distance_to(Vector2(0.5, 7.2)) < 4.5:
			continue
		var y: float = _terrain.get_height(x, z) - 0.05
		var sc: float = rng.randf_range(0.85, 1.35)
		_place("res://assets/models/nature/" + accents[i % accents.size()], Vector3(x, y, z), rng.randf_range(0.0, 360.0), Vector3(sc, sc, sc))


func _scatter_dense_foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7788

	var green_grass_xf: Array[Transform3D] = []
	var autumn_grass_xf: Array[Transform3D] = []
	var flowers_xf: Array[Transform3D] = []
	var clovers_xf: Array[Transform3D] = []

	# Carpet the hillsides with 450+ lush stylized grass tufts & flowers (carved cleanly around the trail!)
	for i in 460:
		var x: float = rng.randf_range(-16.0, 16.0)
		var z: float = rng.randf_range(-22.0, 6.5)
		if _terrain.get_trail_mask(x, z, 2.25) > 0.25:
			continue
		if Vector2(x, z).distance_to(Vector2(0.5, 7.2)) < 3.6:
			continue
		var y: float = _terrain.get_height(x, z) - 0.04
		var sc: float = rng.randf_range(0.9, 1.55)
		var basis: Basis = Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		var xf := Transform3D(basis, Vector3(x, y, z))

		var weights: Color = _terrain.get_biome_weights(x, z)
		if weights.g > 0.52:
			autumn_grass_xf.append(xf)
		else:
			green_grass_xf.append(xf)

		if i % 5 == 0:
			flowers_xf.append(xf)
		elif i % 4 == 0:
			clovers_xf.append(xf)

	_terrain.scatter_multimesh("res://assets/models/nature/Grass_Common_Tall.gltf", green_grass_xf, Color(0.55, 0.92, 0.24))
	_terrain.scatter_multimesh("res://assets/models/nature/Grass_Wispy_Tall.gltf", autumn_grass_xf, Color(0.96, 0.72, 0.22))
	_terrain.scatter_multimesh("res://assets/models/nature/Flower_3_Group.gltf", flowers_xf)
	_terrain.scatter_multimesh("res://assets/models/nature/Clover_1.gltf", clovers_xf)


func _tint_foliage(node: Node, tint: Color) -> void:
	if node == null:
		return
	var foliage_shader: Shader = load("res://assets/shaders/terrain/stylized_foliage.gdshader") as Shader
	_apply_foliage_recursive(node, foliage_shader, tint)


func _apply_foliage_recursive(node: Node, foliage_shader: Shader, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = mat as StandardMaterial3D
				var mat_name: String = sm.resource_name.to_lower()
				if mat_name.contains("leaves") or mat_name.contains("leaf") or mat_name.contains("pine"):
					if foliage_shader != null and sm.albedo_texture != null:
						var sh_mat := ShaderMaterial.new()
						sh_mat.shader = foliage_shader
						sh_mat.set_shader_parameter("leaf_texture", sm.albedo_texture)
						sh_mat.set_shader_parameter("color_top", tint)
						sh_mat.set_shader_parameter("color_bottom", tint.darkened(0.38))
						sh_mat.set_shader_parameter("wind_strength", 0.09)
						mi.set_surface_override_material(surf, sh_mat)
					else:
						var dup: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						dup.albedo_color = tint
						mi.set_surface_override_material(surf, dup)
	for child in node.get_children():
		_apply_foliage_recursive(child, foliage_shader, tint)


func _setup_sun_motes() -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 55
	particles.lifetime = 5.0
	particles.position = Vector3(1.0, 3.0, -5.0)

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(11.0, 3.0, 10.0)
	proc.direction = Vector3(0.45, 0.2, 0.1)
	proc.spread = 30.0
	proc.initial_velocity_min = 0.4
	proc.initial_velocity_max = 0.95
	proc.gravity = Vector3(0.0, -0.04, 0.0)
	proc.scale_min = 0.7
	proc.scale_max = 1.4
	particles.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.96, 0.72, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.92, 0.55)
	mat.emission_energy_multiplier = 1.8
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
