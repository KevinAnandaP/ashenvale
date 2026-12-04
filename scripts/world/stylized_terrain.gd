class_name StylizedTerrain
extends Node3D
## Generates a sculpted, rolling stylized terrain mesh with smooth biome/path vertex masks,
## exact height sampling for prop placement, optional physics collision, and dense MultiMesh grass scattering.

const TERRAIN_SHADER_PATH := "res://assets/shaders/terrain/stylized_terrain.gdshader"

@export var terrain_size: Vector2 = Vector2(90.0, 90.0)
@export var subdivisions: int = 84
@export var generate_collision: bool = false
@export var hill_amplitude: float = 4.2

var _mesh_instance: MeshInstance3D = null
var _noise_macro := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _path_curve_offset: float = 0.0


func configure_noise(seed_val: int = 1337) -> void:
	_noise_macro.seed = seed_val
	_noise_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_macro.frequency = 0.026
	_noise_macro.fractal_octaves = 3

	_noise_detail.seed = seed_val + 99
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.frequency = 0.075
	_noise_detail.fractal_octaves = 2


## Returns the winding dirt trail X-center for any Z coordinate.
func get_trail_center_x(z: float) -> float:
	return sin(z * 0.13 + _path_curve_offset) * 2.8 + cos(z * 0.06) * 1.4


## Returns 1.0 directly on the dirt trail, fading to 0.0 outside the trail width.
func get_trail_mask(x: float, z: float, half_width: float = 2.2) -> float:
	var dist: float = absf(x - get_trail_center_x(z))
	return clampf(1.0 - smoothstep(half_width * 0.45, half_width, dist), 0.0, 1.0)


## Computes smooth rolling hills while keeping the winding trail gentle and walkable.
func get_height(x: float, z: float) -> float:
	var macro_h: float = _noise_macro.get_noise_2d(x, z) * hill_amplitude
	var detail_h: float = _noise_detail.get_noise_2d(x, z) * (hill_amplitude * 0.22)
	# Gentle rising ridge along left & right flanks + distant hills in the back (-Z)
	var flank_rise: float = clampf((absf(x - get_trail_center_x(z)) - 4.0) * 0.14, 0.0, 6.0)
	var back_hill: float = clampf((-z - 10.0) * 0.16, 0.0, 7.5)
	var raw_h: float = macro_h + detail_h + flank_rise + back_hill
	# Flatten slightly along the dirt trail so paths feel natural and carved
	var trail: float = get_trail_mask(x, z, 3.0)
	var trail_base: float = macro_h * 0.35 + back_hill * 0.55
	return lerpf(raw_h, trail_base, trail * 0.72)


## Returns vertex weights: R = dirt trail, G = autumn golden grass, B = desert sand.
func get_biome_weights(x: float, z: float) -> Color:
	var dirt: float = get_trail_mask(x, z, 2.5)
	# Right flank (+X) transitions smoothly into warm Autumn golden hills (like Reference Image 2!)
	var autumn_grad: float = smoothstep(1.5, 11.5, x + _noise_macro.get_noise_2d(x * 1.4, z * 1.4) * 4.5)
	return Color(dirt, autumn_grad, 0.0, 1.0)


func build_terrain() -> void:
	if _mesh_instance != null:
		_mesh_instance.queue_free()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_x: float = terrain_size.x * 0.5
	var half_z: float = terrain_size.y * 0.5
	var step_x: float = terrain_size.x / float(subdivisions)
	var step_z: float = terrain_size.y / float(subdivisions)

	var verts: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []
	var row_len: int = subdivisions + 1

	for iz in row_len:
		var z: float = -half_z + float(iz) * step_z
		for ix in row_len:
			var x: float = -half_x + float(ix) * step_x
			verts.append(Vector3(x, get_height(x, z), z))
			colors.append(get_biome_weights(x, z))
			uvs.append(Vector2(float(ix) / float(subdivisions), float(iz) / float(subdivisions)))

	for iz in subdivisions:
		for ix in subdivisions:
			var i00: int = iz * row_len + ix
			var i10: int = i00 + 1
			var i01: int = (iz + 1) * row_len + ix
			var i11: int = i01 + 1

			_push_vert(st, verts[i00], colors[i00], uvs[i00])
			_push_vert(st, verts[i10], colors[i10], uvs[i10])
			_push_vert(st, verts[i11], colors[i11], uvs[i11])

			_push_vert(st, verts[i00], colors[i00], uvs[i00])
			_push_vert(st, verts[i11], colors[i11], uvs[i11])
			_push_vert(st, verts[i01], colors[i01], uvs[i01])

	st.generate_normals()
	var arr_mesh: ArrayMesh = st.commit()

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "TerrainMesh"
	_mesh_instance.mesh = arr_mesh
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		var mat := ShaderMaterial.new()
		mat.shader = load(TERRAIN_SHADER_PATH) as Shader
		_mesh_instance.material_override = mat
	add_child(_mesh_instance)

	if generate_collision:
		var body := StaticBody3D.new()
		body.name = "TerrainCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = arr_mesh.create_trimesh_shape()
		body.add_child(col)
		add_child(body)


func _push_vert(st: SurfaceTool, v: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(v)


## Extracts the first Mesh from a glTF PackedScene and scatters hundreds of instances
## across the sculpted terrain using a single draw call (MultiMeshInstance3D).
func scatter_multimesh(
	gltf_path: String,
	transforms: Array[Transform3D],
	tint: Color = Color.WHITE
) -> MultiMeshInstance3D:
	if transforms.is_empty() or not ResourceLoader.exists(gltf_path):
		return null
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return null
	var temp: Node = packed.instantiate()
	var src_mi: MeshInstance3D = _find_first_mesh_instance(temp)
	if src_mi == null or src_mi.mesh == null:
		temp.free()
		return null
	var mesh_copy: Mesh = src_mi.mesh.duplicate() as Mesh
	temp.free()

	if tint != Color.WHITE:
		var foliage_shader: Shader = load("res://assets/shaders/terrain/stylized_foliage.gdshader") as Shader
		for s in mesh_copy.get_surface_count():
			if foliage_shader != null:
				var sh_mat := ShaderMaterial.new()
				sh_mat.shader = foliage_shader
				sh_mat.set_shader_parameter("use_alpha_mask", false)
				sh_mat.set_shader_parameter("color_top", tint)
				sh_mat.set_shader_parameter("color_bottom", tint.darkened(0.42))
				sh_mat.set_shader_parameter("wind_strength", 0.06)
				sh_mat.set_shader_parameter("wind_speed", 2.0)
				mesh_copy.surface_set_material(s, sh_mat)
			else:
				var base_mat: Material = mesh_copy.surface_get_material(s)
				if base_mat is StandardMaterial3D:
					var mdup: StandardMaterial3D = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					mdup.albedo_color = tint
					mesh_copy.surface_set_material(s, mdup)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_copy
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found: MeshInstance3D = _find_first_mesh_instance(child)
		if found != null:
			return found
	return null
