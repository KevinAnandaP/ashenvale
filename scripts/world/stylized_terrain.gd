class_name StylizedTerrain
extends Node3D
## Open-World Stylized Terrain Engine supporting:
## - Single-region vistas (Menu Diorama / Character Creator)
## - Massive 1,280m x 1,280m+ chunk-streamed Open Worlds with on-demand build_single_chunk(),
##   analytical cross-chunk normals (zero seams), cached MultiMesh source meshes (zero stutter),
##   and a low-res distant mountain horizon backdrop!

const TERRAIN_SHADER_PATH := "res://assets/shaders/terrain/stylized_terrain.gdshader"
const FOLIAGE_SHADER_PATH := "res://assets/shaders/terrain/stylized_foliage.gdshader"

@export var terrain_size: Vector2 = Vector2(180.0, 180.0)
@export var chunk_grid: Vector2i = Vector2i(2, 2)
@export var subdivisions_per_chunk: int = 48
@export var generate_collision: bool = false
@export var hill_amplitude: float = 4.6
@export var open_world_mode: bool = false
@export var foliage_visibility_range: float = 95.0

var _chunks_root: Node3D = null
var _shared_material: ShaderMaterial = null
var _horizon_material: ShaderMaterial = null
var _foliage_shader: Shader = null
var _mesh_cache: Dictionary = {} # key: gltf_path + tint_hex -> Mesh

var _noise_macro := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _noise_biome := FastNoiseLite.new()
var _path_curve_offset: float = 0.0


func configure_noise(seed_val: int = 1337) -> void:
	_noise_macro.seed = seed_val
	_noise_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_macro.frequency = 0.0055 if open_world_mode else 0.024
	_noise_macro.fractal_octaves = 4

	_noise_detail.seed = seed_val + 99
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.frequency = 0.032 if open_world_mode else 0.055
	_noise_detail.fractal_octaves = 2

	_noise_biome.seed = seed_val + 777
	_noise_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_biome.frequency = 0.004 if open_world_mode else 0.008
	_noise_biome.fractal_octaves = 2

	if _shared_material == null and ResourceLoader.exists(TERRAIN_SHADER_PATH):
		_shared_material = ShaderMaterial.new()
		_shared_material.shader = load(TERRAIN_SHADER_PATH) as Shader
	if _shared_material != null:
		_shared_material.set_shader_parameter("is_open_world", open_world_mode)
	if _foliage_shader == null and ResourceLoader.exists(FOLIAGE_SHADER_PATH):
		_foliage_shader = load(FOLIAGE_SHADER_PATH) as Shader


## Returns the main North-South road X-center for any Z coordinate.
func get_trail_center_x(z: float) -> float:
	if open_world_mode:
		return sin(z * 0.011 + _path_curve_offset) * 32.0 + cos(z * 0.0055) * 16.0
	return sin(z * 0.12 + _path_curve_offset) * 3.0 + cos(z * 0.055) * 1.6


## Returns the East-West crossroad Z-center linking Desert Badlands <-> Emerald Glade <-> Autumn Ridge.
func get_crossroad_center_z(x: float) -> float:
	return sin(x * 0.010 + 1.2) * 28.0 + cos(x * 0.0048) * 12.0


## Returns 1.0 directly on a sculpted dirt trail, fading smoothly to 0.0 off-trail.
func get_trail_mask(x: float, z: float, half_width: float = 3.2) -> float:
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
	var detail_h: float = _noise_detail.get_noise_2d(x, z) * (hill_amplitude * 0.16)

	if open_world_mode:
		var half_x: float = terrain_size.x * 0.5
		var half_z: float = terrain_size.y * 0.5
		var edge_ratio: float = maxf(absf(x) / half_x, absf(z) / half_z)
		# Dramatic natural mountain rim around the 1,280m outer boundary
		var rim_rise: float = smoothstep(0.82, 1.0, edge_ratio) * 58.0
		var ridge_boost: float = smoothstep(95.0, 340.0, absf(x)) * 10.0
		var raw_h: float = macro_h + detail_h + ridge_boost + rim_rise
		# Keep the central Ranger Outpost Glade (r < 19m) 100% flat at y=0.30 so courtyard bricks never clip grass!
		var hub_flat: float = 1.0 - smoothstep(19.0, 44.0, Vector2(x, z).length())
		raw_h = lerpf(raw_h, 0.3, hub_flat)
		# Soften slope along main roads so travel is scenic and walkable
		var trail: float = get_trail_mask(x, z, 5.5)
		var road_h: float = lerpf(raw_h, macro_h * 0.48 + rim_rise * 0.5, trail * 0.52)
		return lerpf(road_h, 0.3, hub_flat)

	var flank_rise: float = clampf((absf(x - get_trail_center_x(z)) - 4.0) * 0.15, 0.0, 11.0)
	var back_hill: float = clampf((-z - 10.0) * 0.20, 0.0, 16.0)
	var raw_d: float = macro_h + detail_h + flank_rise + back_hill
	var trail_d: float = get_trail_mask(x, z, 3.0)
	var trail_base: float = macro_h * 0.35 + back_hill * 0.55
	return lerpf(raw_d, trail_base, trail_d * 0.72)


## Analytical gradient normal so chunk seams are 100% invisible across all streamed chunks!
func get_terrain_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.6
	var hL: float = get_height(x - eps, z)
	var hR: float = get_height(x + eps, z)
	var hD: float = get_height(x, z - eps)
	var hU: float = get_height(x, z + eps)
	return Vector3(hL - hR, 2.0 * eps, hD - hU).normalized()


## Returns vertex weights: R = dirt trail, G = autumn golden grass, B = desert sand.
func get_biome_weights(x: float, z: float) -> Color:
	var dirt: float = get_trail_mask(x, z, 3.8 if open_world_mode else 2.5)
	var warp: float = _noise_biome.get_noise_2d(x, z) * (65.0 if open_world_mode else 4.5)

	if open_world_mode:
		var autumn_w: float = smoothstep(85.0, 210.0, x + warp)
		var desert_w: float = smoothstep(-85.0, -210.0, x + warp)
		return Color(dirt, autumn_w, desert_w, 1.0)

	var autumn_grad: float = smoothstep(1.5, 11.5, x + warp)
	return Color(dirt, autumn_grad, 0.0, 1.0)


## Builds all chunks at once (used by MenuDiorama and fixed vistas).
func build_terrain() -> void:
	if _chunks_root != null:
		_chunks_root.queue_free()
	_chunks_root = Node3D.new()
	_chunks_root.name = "TerrainChunks"
	add_child(_chunks_root)

	var chunk_w: float = terrain_size.x / float(maxi(1, chunk_grid.x))
	var chunk_d: float = terrain_size.y / float(maxi(1, chunk_grid.y))
	var start_x: float = -terrain_size.x * 0.5
	var start_z: float = -terrain_size.y * 0.5

	for cz in maxi(1, chunk_grid.y):
		for cx in maxi(1, chunk_grid.x):
			var ox: float = start_x + float(cx) * chunk_w
			var oz: float = start_z + float(cz) * chunk_d
			var node: Node3D = build_region_mesh(ox, oz, chunk_w, chunk_d, subdivisions_per_chunk, generate_collision)
			node.name = "Chunk_%d_%d" % [cx, cz]
			_chunks_root.add_child(node)


## Builds one seamless streamed chunk covering [ox..ox+w] x [oz..oz+d] with optional trimesh collision.
func build_region_mesh(
	ox: float,
	oz: float,
	w: float,
	d: float,
	subs: int,
	with_collision: bool,
	y_offset: float = 0.0
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var clamped_subs: int = maxi(8, subs)
	var row_len: int = clamped_subs + 1
	var step_x: float = w / float(clamped_subs)
	var step_z: float = d / float(clamped_subs)

	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []

	for iz in row_len:
		var z: float = oz + float(iz) * step_z
		for ix in row_len:
			var x: float = ox + float(ix) * step_x
			verts.append(Vector3(x, get_height(x, z) + y_offset, z))
			norms.append(get_terrain_normal(x, z))
			colors.append(get_biome_weights(x, z))
			uvs.append(Vector2(float(ix) / float(clamped_subs), float(iz) / float(clamped_subs)))

	for iz in clamped_subs:
		for ix in clamped_subs:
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
	mi.mesh = arr_mesh
	if _shared_material != null:
		mi.material_override = _shared_material

	if with_collision:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = arr_mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)

	return mi


## Builds a lightweight low-res full-map horizon terrain skirt whose pixels inside the
## active high-res streamed chunks are discarded cleanly in the shader (ZERO valley poke-through!).
func build_horizon_backdrop(subdivisions: int = 64) -> MeshInstance3D:
	var half_x: float = terrain_size.x * 0.5
	var half_z: float = terrain_size.y * 0.5
	var mi: MeshInstance3D = build_region_mesh(-half_x, -half_z, terrain_size.x, terrain_size.y, subdivisions, false, -0.35)
	mi.name = "DistantHorizonBackdrop"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		_horizon_material = ShaderMaterial.new()
		_horizon_material.shader = load(TERRAIN_SHADER_PATH) as Shader
		_horizon_material.set_shader_parameter("is_open_world", open_world_mode)
		_horizon_material.set_shader_parameter("is_horizon_backdrop", true)
		_horizon_material.set_shader_parameter("active_bounds", Vector4(-80.0, -80.0, 80.0, 80.0))
		mi.material_override = _horizon_material
	add_child(mi)
	return mi


## Updates the horizon shader cutout rectangle to match the currently loaded high-res chunk ring.
func set_horizon_cutout(min_x: float, min_z: float, max_x: float, max_z: float) -> void:
	if _horizon_material != null:
		# Slight 1.5m inset ensures zero tiny pinhole crack at the outer seam!
		_horizon_material.set_shader_parameter("active_bounds", Vector4(min_x + 1.5, min_z + 1.5, max_x - 1.5, max_z - 1.5))


func _push_vert(st: SurfaceTool, v: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(v)


## Creates a batched MultiMeshInstance3D parented to target_parent (or self), using a cached mesh copy
## so streaming chunks never stall reloading glTFs from disk!
func scatter_multimesh(
	gltf_path: String,
	transforms: Array[Transform3D],
	tint: Color = Color.WHITE,
	target_parent: Node = null,
	cast_shadows: bool = true,
	vis_range_override: float = -1.0
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mesh_copy: Mesh = _get_cached_foliage_mesh(gltf_path, tint)
	if mesh_copy == null:
		return null

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_copy
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vis_end: float = vis_range_override if vis_range_override > 0.0 else foliage_visibility_range
	mmi.visibility_range_end = vis_end
	mmi.visibility_range_end_margin = clampf(vis_end * 0.18, 10.0, 24.0)
	mmi.set_meta("is_short_grass", vis_range_override > 0.0)
	var parent_node: Node = target_parent if target_parent != null else self
	parent_node.add_child(mmi)
	return mmi


func _get_cached_foliage_mesh(gltf_path: String, tint: Color) -> Mesh:
	var key: String = gltf_path + "|" + tint.to_html()
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	if not ResourceLoader.exists(gltf_path):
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
		for s in mesh_copy.get_surface_count():
			if _foliage_shader != null:
				var sh_mat := ShaderMaterial.new()
				sh_mat.shader = _foliage_shader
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

	_mesh_cache[key] = mesh_copy
	return mesh_copy


func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found: MeshInstance3D = _find_first_mesh_instance(child)
		if found != null:
			return found
	return null
