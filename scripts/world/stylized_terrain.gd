class_name StylizedTerrain
extends Node3D
## Open-World Stylized Terrain Engine supporting both single-region vistas (Menu/Creator)
## and large multi-chunk Open Worlds (e.g. 480m x 480m+ across 4 distinct biomes)
## with seamless edge normals, per-chunk trimesh collision, exact height sampling,
## and batched MultiMeshInstance3D foliage carpets.

const TERRAIN_SHADER_PATH := "res://assets/shaders/terrain/stylized_terrain.gdshader"
const FOLIAGE_SHADER_PATH := "res://assets/shaders/terrain/stylized_foliage.gdshader"

@export var terrain_size: Vector2 = Vector2(160.0, 160.0)
@export var chunk_grid: Vector2i = Vector2i(1, 1) # e.g. (4, 4) for 480x480 open world!
@export var subdivisions_per_chunk: int = 64
@export var generate_collision: bool = false
@export var hill_amplitude: float = 4.6
@export var open_world_mode: bool = false

var _chunks_root: Node3D = null
var _shared_material: ShaderMaterial = null
var _noise_macro := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _noise_biome := FastNoiseLite.new()
var _path_curve_offset: float = 0.0


func configure_noise(seed_val: int = 1337) -> void:
	_noise_macro.seed = seed_val
	_noise_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_macro.frequency = 0.011 if open_world_mode else 0.024
	_noise_macro.fractal_octaves = 4

	_noise_detail.seed = seed_val + 99
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.frequency = 0.055
	_noise_detail.fractal_octaves = 2

	_noise_biome.seed = seed_val + 777
	_noise_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_biome.frequency = 0.008
	_noise_biome.fractal_octaves = 2


## Returns the main North-South road X-center for any Z coordinate.
func get_trail_center_x(z: float) -> float:
	if open_world_mode:
		return sin(z * 0.028 + _path_curve_offset) * 18.0 + cos(z * 0.013) * 9.0
	return sin(z * 0.12 + _path_curve_offset) * 3.0 + cos(z * 0.055) * 1.6


## Returns the East-West crossroad Z-center (used in Open World mode to link Desert <-> Glade <-> Autumn Ridge).
func get_crossroad_center_z(x: float) -> float:
	return sin(x * 0.025 + 1.2) * 14.0


## Returns 1.0 directly on a sculpted dirt trail, fading smoothly to 0.0 off-trail.
func get_trail_mask(x: float, z: float, half_width: float = 2.6) -> float:
	var ns_dist: float = absf(x - get_trail_center_x(z))
	var ns_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, ns_dist), 0.0, 1.0)
	if not open_world_mode:
		return ns_mask
	var ew_dist: float = absf(z - get_crossroad_center_z(x))
	var ew_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, ew_dist), 0.0, 1.0)
	return maxf(ns_mask, ew_mask)


## Computes smooth rolling hills, mountain rims, and walkable carved roads/glade hub.
func get_height(x: float, z: float) -> float:
	var macro_h: float = _noise_macro.get_noise_2d(x, z) * hill_amplitude
	var detail_h: float = _noise_detail.get_noise_2d(x, z) * (hill_amplitude * 0.18)

	if open_world_mode:
		var half_x: float = terrain_size.x * 0.5
		var half_z: float = terrain_size.y * 0.5
		var edge_ratio: float = maxf(absf(x) / half_x, absf(z) / half_z)
		# Natural mountain rim around the outer border of the open world
		var rim_rise: float = smoothstep(0.74, 1.0, edge_ratio) * 26.0
		# Gentle elevated Autumn Ridge in the East (+X) and Mesa Hills in the West (-X)
		var ridge_boost: float = smoothstep(40.0, 140.0, absf(x)) * 5.5
		var raw_h: float = macro_h + detail_h + ridge_boost + rim_rise
		# Keep the central Ranger Outpost Glade (radius 24m) gently flat for cottages & camp
		var hub_flat: float = 1.0 - smoothstep(14.0, 32.0, Vector2(x, z).length())
		raw_h = lerpf(raw_h, 0.25, hub_flat * 0.85)
		# Soften slope along main roads
		var trail: float = get_trail_mask(x, z, 4.5)
		return lerpf(raw_h, macro_h * 0.45 + rim_rise * 0.5, trail * 0.55)

	# Vista / Diorama mode: dramatic rolling flanks & distant mountain horizon
	var flank_rise: float = clampf((absf(x - get_trail_center_x(z)) - 4.0) * 0.15, 0.0, 11.0)
	var back_hill: float = clampf((-z - 10.0) * 0.20, 0.0, 16.0)
	var raw_d: float = macro_h + detail_h + flank_rise + back_hill
	var trail_d: float = get_trail_mask(x, z, 3.0)
	var trail_base: float = macro_h * 0.35 + back_hill * 0.55
	return lerpf(raw_d, trail_base, trail_d * 0.72)


## Analytical gradient normal so chunk seams are 100% invisible across the entire open world!
func get_terrain_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.45
	var hL: float = get_height(x - eps, z)
	var hR: float = get_height(x + eps, z)
	var hD: float = get_height(x, z - eps)
	var hU: float = get_height(x, z + eps)
	return Vector3(hL - hR, 2.0 * eps, hD - hU).normalized()


## Returns vertex weights: R = dirt trail, G = autumn golden grass, B = desert sand.
func get_biome_weights(x: float, z: float) -> Color:
	var dirt: float = get_trail_mask(x, z, 3.2 if open_world_mode else 2.5)
	var warp: float = _noise_biome.get_noise_2d(x, z) * (24.0 if open_world_mode else 4.5)

	if open_world_mode:
		var autumn_w: float = smoothstep(35.0, 95.0, x + warp)
		var desert_w: float = smoothstep(-35.0, -95.0, x + warp)
		return Color(dirt, autumn_w, desert_w, 1.0)

	var autumn_grad: float = smoothstep(1.5, 11.5, x + warp)
	return Color(dirt, autumn_grad, 0.0, 1.0)


func build_terrain() -> void:
	if _chunks_root != null:
		_chunks_root.queue_free()
	_chunks_root = Node3D.new()
	_chunks_root.name = "TerrainChunks"
	add_child(_chunks_root)

	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		_shared_material = ShaderMaterial.new()
		_shared_material.shader = load(TERRAIN_SHADER_PATH) as Shader

	var chunk_w: float = terrain_size.x / float(maxi(1, chunk_grid.x))
	var chunk_d: float = terrain_size.y / float(maxi(1, chunk_grid.y))
	var start_x: float = -terrain_size.x * 0.5
	var start_z: float = -terrain_size.y * 0.5

	for cz in maxi(1, chunk_grid.y):
		for cx in maxi(1, chunk_grid.x):
			var ox: float = start_x + float(cx) * chunk_w
			var oz: float = start_z + float(cz) * chunk_d
			_build_chunk(cx, cz, ox, oz, chunk_w, chunk_d)


func _build_chunk(cx: int, cz: int, ox: float, oz: float, w: float, d: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var subs: int = maxi(8, subdivisions_per_chunk)
	var row_len: int = subs + 1
	var step_x: float = w / float(subs)
	var step_z: float = d / float(subs)

	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []

	for iz in row_len:
		var z: float = oz + float(iz) * step_z
		for ix in row_len:
			var x: float = ox + float(ix) * step_x
			verts.append(Vector3(x, get_height(x, z), z))
			norms.append(get_terrain_normal(x, z))
			colors.append(get_biome_weights(x, z))
			uvs.append(Vector2(float(ix) / float(subs), float(iz) / float(subs)))

	for iz in subs:
		for ix in subs:
			var i00: int = iz * row_len + ix
			var i10: int = i00 + 1
			var i01: int = (iz + 1) * row_len + ix
			var i11: int = i01 + 1

			_push_vert(st, verts[i00], norms[i00], colors[i00], uvs[i00])
			_push_vert(st, verts[i10], norms[i10], colors[i10], uvs[i10])
			_push_vert(st, verts[i11], norms[i11], colors[i11], uvs[i11])

			_push_vert(st, verts[i00], norms[i00], colors[i00], uvs[i00])
			_push_vert(st, verts[i11], norms[i11], colors[i11], uvs[i11])
			_push_vert(st, verts[i01], norms[i01], colors[i01], uvs[i01])

	var arr_mesh: ArrayMesh = st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "Chunk_%d_%d" % [cx, cz]
	mi.mesh = arr_mesh
	if _shared_material != null:
		mi.material_override = _shared_material
	_chunks_root.add_child(mi)

	if generate_collision:
		var body := StaticBody3D.new()
		body.name = "Col_%d_%d" % [cx, cz]
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = arr_mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)


func _push_vert(st: SurfaceTool, v: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(v)


## Extracts the first Mesh from a glTF PackedScene and scatters instances in a single draw call.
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
		var foliage_shader: Shader = load(FOLIAGE_SHADER_PATH) as Shader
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
