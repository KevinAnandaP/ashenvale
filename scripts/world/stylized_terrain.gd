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
var road_network: WorldRoadNetwork = null

# Precomputed flat settlement pad arrays for zero-allocation AABB-rejected get_height()!
var _pad_x := PackedFloat32Array()
var _pad_z := PackedFloat32Array()
var _pad_inner := PackedFloat32Array()
var _pad_outer := PackedFloat32Array()
var _pad_outer_sq := PackedFloat32Array()
var _pad_h := PackedFloat32Array()


func set_road_network(net: WorldRoadNetwork) -> void:
	road_network = net
	_rebuild_pad_cache()
	_sync_road_uniforms(_shared_material)
	_sync_road_uniforms(_horizon_material)


func _rebuild_pad_cache() -> void:
	_pad_x.clear()
	_pad_z.clear()
	_pad_inner.clear()
	_pad_outer.clear()
	_pad_outer_sq.clear()
	_pad_h.clear()
	if road_network == null:
		return
	var pads: Array[Vector3] = road_network.get_settlement_pads()
	for pad in pads:
		if absf(pad.x) < 1.0 and absf(pad.y) < 1.0:
			continue
		var inner_r: float = pad.z
		var outer_r: float = inner_r + 22.0
		var ph: float = _noise_macro.get_noise_2d(pad.x, pad.y) * hill_amplitude * 0.52 + smoothstep(200.0, 740.0, absf(pad.x)) * 9.0
		_pad_x.append(pad.x)
		_pad_z.append(pad.y)
		_pad_inner.append(inner_r)
		_pad_outer.append(outer_r)
		_pad_outer_sq.append(outer_r * outer_r)
		_pad_h.append(ph)


func _sync_road_uniforms(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	if open_world_mode and road_network != null and road_network.road_texture != null:
		mat.set_shader_parameter("use_road_field", true)
		mat.set_shader_parameter("road_field_tex", road_network.road_texture)
		mat.set_shader_parameter("road_field_size", terrain_size.x)
		mat.set_shader_parameter("road_field_max_dist", WorldRoadNetwork.MAX_DIST)
	else:
		mat.set_shader_parameter("use_road_field", false)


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


## Returns the main North-South highway X-center for any Z coordinate (passes cleanly through Outpost 0,0).
func get_trail_center_x(z: float) -> float:
	if open_world_mode:
		return sin(z * 0.0075 + _path_curve_offset) * 44.0 + sin(z * 0.0036) * 22.0
	return sin(z * 0.12 + _path_curve_offset) * 3.0 + cos(z * 0.055) * 1.6


## Returns the East-West trade road Z-center linking Badlands <-> Outpost <-> Autumn Ridge.
func get_crossroad_center_z(x: float) -> float:
	return sin(x * 0.0070) * 38.0 + sin(x * 0.0034) * 18.0


## Returns the organic radius of the Inner Ring Road (~290m) or Outer Frontier Ring Road (~680m).
func get_ring_road_radius(angle: float, outer: bool = false) -> float:
	if outer:
		return 680.0 + cos(angle * 4.0 - 0.5) * 34.0 + sin(angle * 2.0 + 0.8) * 20.0
	return 290.0 + sin(angle * 3.0 + 0.4) * 24.0 + cos(angle * 5.0) * 12.0


## Returns 1.0 directly on any carved road (N-S Highway, E-W Trade Road, Inner & Outer Ring Roads,
## and 4 Diagonal Frontier Trails), fading smoothly to 0.0 off-trail. Matches stylized_terrain.gdshader 1:1!
func get_trail_mask(x: float, z: float, half_width: float = 3.2) -> float:
	if open_world_mode and road_network != null:
		return road_network.sample_road_mask(x, z, half_width)
	var ns_dist: float = absf(x - get_trail_center_x(z))
	var ns_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, ns_dist), 0.0, 1.0)
	if not open_world_mode:
		return ns_mask

	var r: float = sqrt(x * x + z * z)
	var rim_fade: float = 1.0 - smoothstep(980.0, 1080.0, r)
	ns_mask *= rim_fade

	var ew_dist: float = absf(z - get_crossroad_center_z(x))
	var ew_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, ew_dist), 0.0, 1.0) * rim_fade

	# Concentric Ring Roads (Inner ~290m + Outer Frontier ~680m)
	var ang: float = atan2(z, x)
	var r1_dist: float = absf(r - get_ring_road_radius(ang, false))
	var r1_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, r1_dist), 0.0, 1.0)
	var r2_dist: float = absf(r - get_ring_road_radius(ang, true))
	var r2_mask: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, r2_dist), 0.0, 1.0)

	# Four Diagonal Frontier Trails branching from the Inner Ring Road out to r ~ 940m!
	var diag_gate: float = smoothstep(235.0, 275.0, r) * (1.0 - smoothstep(910.0, 970.0, r))
	var diag_mask: float = 0.0
	if diag_gate > 0.005:
		var u1: float = (x + z) * 0.70710678
		var s1: float = (x - z) * 0.70710678
		var d1_dist: float = absf(u1 - sin(s1 * 0.0085) * 28.0)
		var d1_m: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, d1_dist), 0.0, 1.0)
		var u2: float = (x - z) * 0.70710678
		var s2: float = (x + z) * 0.70710678
		var d2_dist: float = absf(u2 - sin(s2 * 0.0085 + 0.9) * 28.0)
		var d2_m: float = clampf(1.0 - smoothstep(half_width * 0.45, half_width, d2_dist), 0.0, 1.0)
		diag_mask = maxf(d1_m, d2_m) * diag_gate

	return maxf(maxf(ns_mask, ew_mask), maxf(maxf(r1_mask, r2_mask), diag_mask))


## Computes smooth rolling hills, mountain rims, flat settlement plateaus, and walkable carved roads.
func get_height(x: float, z: float) -> float:
	var macro_h: float = _noise_macro.get_noise_2d(x, z) * hill_amplitude
	var detail_h: float = _noise_detail.get_noise_2d(x, z) * (hill_amplitude * 0.16)

	if open_world_mode:
		var half_x: float = terrain_size.x * 0.5
		var half_z: float = terrain_size.y * 0.5
		var edge_ratio: float = maxf(absf(x) / half_x, absf(z) / half_z)
		# Dramatic natural mountain rim around the 2,560m outer boundary
		var rim_rise: float = smoothstep(0.84, 1.0, edge_ratio) * 68.0
		var ridge_boost: float = smoothstep(200.0, 740.0, absf(x)) * 12.0
		var raw_h: float = macro_h + detail_h + ridge_boost + rim_rise
		# Keep the central Ranger Outpost Glade + Tavern Guildhall (r < 28m) 100% flat at y=0.30 so floors never clip grass!
		var hub_flat: float = 1.0 - smoothstep(28.0, 58.0, Vector2(x, z).length())
		raw_h = lerpf(raw_h, 0.3, hub_flat)
		# Soften slope along the entire multi-route road network so travel is scenic and smooth
		var trail: float = get_trail_mask(x, z, 5.8)
		var road_h: float = lerpf(raw_h, macro_h * 0.48 + ridge_boost * 0.72 + rim_rise * 0.5, trail * 0.52)
		var final_h: float = lerpf(road_h, 0.3, hub_flat)
		# Gently level every settlement & major landmark pad using fast AABB-rejected precomputed cache!
		var pad_n: int = _pad_x.size()
		if pad_n > 0:
			for pi in pad_n:
				var outer_r: float = _pad_outer[pi]
				var dx: float = x - _pad_x[pi]
				if absf(dx) >= outer_r:
					continue
				var dz: float = z - _pad_z[pi]
				if absf(dz) >= outer_r:
					continue
				var d2: float = dx * dx + dz * dz
				if d2 < _pad_outer_sq[pi]:
					var sf: float = 1.0 - smoothstep(_pad_inner[pi], outer_r, sqrt(d2))
					final_h = lerpf(final_h, _pad_h[pi], sf)
		elif road_network == null:
			var settlements: Array[Vector2] = [
				Vector2(18.0, 296.0),
				Vector2(465.0, 14.0),
				Vector2(-465.0, 14.0),
				Vector2(495.0, 495.0),
			]
			for sc in settlements:
				var dx: float = x - sc.x
				var dz: float = z - sc.y
				if absf(dx) < 46.0 and absf(dz) < 46.0:
					var d2: float = dx * dx + dz * dz
					if d2 < 2116.0:
						var sf: float = 1.0 - smoothstep(22.0, 46.0, sqrt(d2))
						var pad_h: float = _noise_macro.get_noise_2d(sc.x, sc.y) * hill_amplitude * 0.52 + smoothstep(200.0, 740.0, absf(sc.x)) * 9.0
						final_h = lerpf(final_h, pad_h, sf)
		return final_h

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
	var dirt: float = get_trail_mask(x, z, 4.0 if open_world_mode else 2.5)
	var warp: float = _noise_biome.get_noise_2d(x, z) * (115.0 if open_world_mode else 4.5)

	if open_world_mode:
		var autumn_w: float = smoothstep(195.0, 410.0, x + warp)
		var desert_w: float = smoothstep(-195.0, -410.0, x + warp)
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

	# Precompute a padded (row_len+2)x(row_len+2) height grid once so vertex normals need ZERO extra get_height() calls!
	# Neighboring chunks share identical boundary world samples (ox +/- step_x) -> 100% seamless chunk edges at 4.5x speed!
	var pad_w: int = row_len + 2
	var h_grid := PackedFloat32Array()
	h_grid.resize(pad_w * pad_w)
	for gz in pad_w:
		var z_g: float = oz + float(gz - 1) * step_z
		var row_off: int = gz * pad_w
		for gx in pad_w:
			var x_g: float = ox + float(gx - 1) * step_x
			h_grid[row_off + gx] = get_height(x_g, z_g)

	var inv_subs: float = 1.0 / float(clamped_subs)
	var two_dx: float = step_x * 2.0
	var two_dz: float = step_z * 2.0
	for iz in row_len:
		var z: float = oz + float(iz) * step_z
		var r_c: int = (iz + 1) * pad_w
		var r_u: int = iz * pad_w
		var r_d: int = (iz + 2) * pad_w
		for ix in row_len:
			var x: float = ox + float(ix) * step_x
			var gxi: int = ix + 1
			var h_c: float = h_grid[r_c + gxi]
			var h_l: float = h_grid[r_c + gxi - 1]
			var h_r: float = h_grid[r_c + gxi + 1]
			var h_u: float = h_grid[r_u + gxi]
			var h_d: float = h_grid[r_d + gxi]
			verts.append(Vector3(x, h_c + y_offset, z))
			norms.append(Vector3((h_l - h_r) / two_dx, 1.0, (h_u - h_d) / two_dz).normalized())
			colors.append(get_biome_weights(x, z))
			uvs.append(Vector2(float(ix) * inv_subs, float(iz) * inv_subs))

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
		_sync_road_uniforms(_horizon_material)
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
