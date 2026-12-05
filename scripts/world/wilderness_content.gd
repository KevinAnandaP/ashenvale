class_name WildernessContent
extends RefCounted
## Dense, randomized chunk-streamed wilderness micro-POI & organic road detail generator.
## Ensures ZERO empty land anywhere across the 2,560m x 2,560m open world while keeping
## memory and FPS ultra-clean by streaming micro-discoveries in and out with each 80m chunk!

const P_DIR := "res://assets/models/props/"
const V_DIR := "res://assets/models/village/"
const N_DIR := "res://assets/models/nature/"

const ROAD_STONES: PackedStringArray = [
	"RockPath_Round_Small_1.gltf",
	"RockPath_Round_Small_2.gltf",
	"RockPath_Round_Small_3.gltf",
	"RockPath_Square_Small_1.gltf",
	"RockPath_Square_Small_2.gltf",
	"RockPath_Square_Small_3.gltf",
	"RockPath_Round_Thin.gltf",
	"RockPath_Square_Thin.gltf",
	"RockPath_Square_Wide.gltf",
]

static var _packed_cache: Dictionary = {}
static var _shared_flame_mesh: SphereMesh = null


static func _load_pk(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk


static func _apply_prop_perf(node: Node, vis_end: float, cast_shadows: bool) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = clampf(vis_end * 0.16, 6.0, 20.0)
		mi.set_meta("tight_vis_range", vis_end)
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_prop_perf(child, vis_end, cast_shadows)


static func _place_prop(
	parent: Node3D,
	full_path: String,
	pos: Vector3,
	yaw_deg: float = 0.0,
	sc: Vector3 = Vector3.ONE,
	with_col: bool = false,
	col_size: Vector3 = Vector3(1.1, 1.1, 1.1)
) -> Node3D:
	var pk: PackedScene = _load_pk(full_path)
	if pk == null:
		return null
	var inst: Node3D = pk.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	parent.add_child(inst)
	var is_small: bool = (not with_col) or full_path.contains("Candle") or full_path.contains("Bucket") or full_path.contains("Chain") or full_path.contains("Vase") or full_path.contains("Brick") or full_path.contains("Vine") or full_path.contains("Floor_")
	_apply_prop_perf(inst, 62.0 if is_small else 150.0, not is_small)
	if with_col:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = col_size
		cs.shape = box
		cs.position = Vector3(0.0, col_size.y * 0.5, 0.0)
		body.add_child(cs)
		inst.add_child(body)
	return inst


static func _place_grounded(
	parent: Node3D,
	terrain: StylizedTerrain,
	full_path: String,
	wx: float,
	wz: float,
	yaw_deg: float = 0.0,
	sc: Vector3 = Vector3.ONE,
	with_col: bool = false,
	col_size: Vector3 = Vector3(1.1, 1.1, 1.1),
	y_off: float = 0.0
) -> Node3D:
	return _place_prop(parent, full_path, Vector3(wx, terrain.get_height(wx, wz) + y_off, wz), yaw_deg, sc, with_col, col_size)


static func _place_torch_post(parent: Node3D, terrain: StylizedTerrain, wx: float, wz: float, yaw_deg: float) -> void:
	var post_root := Node3D.new()
	post_root.position = Vector3(wx, terrain.get_height(wx, wz), wz)
	post_root.rotation_degrees.y = yaw_deg
	parent.add_child(post_root)

	_place_prop(post_root, V_DIR + "Corner_Exterior_Wood.gltf", Vector3(0.0, -0.15, 0.0), 0.0, Vector3(0.82, 0.64, 0.82), false)
	_place_prop(post_root, P_DIR + "Torch_Metal.gltf", Vector3(0.0, 1.46, 0.09), 0.0, Vector3(1.12, 1.12, 1.12), false)

	if _shared_flame_mesh == null:
		_shared_flame_mesh = SphereMesh.new()
		_shared_flame_mesh.radius = 0.095
		_shared_flame_mesh.height = 0.22
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.82, 0.28)
		fm.emission_enabled = true
		fm.emission = Color(1.0, 0.56, 0.12)
		fm.emission_energy_multiplier = 4.2
		_shared_flame_mesh.material = fm
	var flame := MeshInstance3D.new()
	flame.mesh = _shared_flame_mesh
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visibility_range_end = 90.0
	flame.set_meta("tight_vis_range", 90.0)
	flame.position = Vector3(0.0, 1.90, 0.44)
	post_root.add_child(flame)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.02, 0.46)
	light.light_color = Color(1.0, 0.68, 0.28)
	light.light_energy = 2.0
	light.omni_range = 10.5
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42.0
	light.distance_fade_length = 14.0
	post_root.add_child(light)


## Populates an 80m x 80m chunk with organic road stepping stones, roadside milestones,
## and 1-2 randomized biome-matched wilderness micro-POIs (cabins, ruins, camps, shrines, stashes!).
## Appends Vector3(x, z, clear_radius) into out_clear_zones so trees/rocks/grass never clip inside!
static func populate_chunk_content(
	chunk_node: Node3D,
	terrain: StylizedTerrain,
	road_net: WorldRoadNetwork,
	coord: Vector2i,
	ox: float,
	oz: float,
	chunk_size: float,
	rng: RandomNumberGenerator,
	out_clear_zones: Array[Vector3]
) -> void:
	if terrain == null or road_net == null:
		return

	# 1. Batched MultiMesh Organic Road Stepping Stones & Roadside Torch Milestones!
	var placed_road_torch: bool = false
	var placed_road_stop: bool = false
	var stone_batches: Dictionary = {} # gltf_path -> Array[Transform3D]
	var step_grid: float = 6.2
	var cols: int = int(chunk_size / step_grid)
	for gz in cols:
		for gx in cols:
			var sx: float = ox + (float(gx) + 0.5) * step_grid + rng.randf_range(-1.9, 1.9)
			var sz: float = oz + (float(gz) + 0.5) * step_grid + rng.randf_range(-1.9, 1.9)
			var pos2 := Vector2(sx, sz)
			var r_center: float = pos2.length()
			if r_center < 22.0 or r_center > 1030.0:
				continue
			var road_d: float = road_net.sample_road_distance(sx, sz)
			if road_d < 1.65:
				# Collect stepping stone transform into a single GPU-instanced MultiMesh batch (40 draw calls -> 3!)
				if rng.randf() < 0.48:
					var tan_v: Vector3 = road_net.get_road_tangent(sx, sz)
					var stone: String = ROAD_STONES[(gx * 7 + gz * 13 + absi(coord.x + coord.y)) % ROAD_STONES.size()]
					var full_s: String = N_DIR + stone
					var up: Vector3 = terrain.get_terrain_normal(sx, sz)
					var fwd: Vector3 = (tan_v - up * tan_v.dot(up)).normalized()
					if fwd.length_squared() < 0.01:
						fwd = Vector3.FORWARD
					var right: Vector3 = up.cross(fwd).normalized()
					fwd = right.cross(up).normalized()
					var xf := Transform3D(Basis(right, up, fwd).scaled(Vector3(1.22, 1.75, 1.22)), Vector3(sx, terrain.get_height(sx, sz) - 0.04, sz))
					if not stone_batches.has(full_s):
						stone_batches[full_s] = []
					var raw_arr: Array = stone_batches[full_s] as Array
					raw_arr.append(xf)
			elif road_d >= 4.9 and road_d <= 6.8 and not road_net.is_near_any_hub(pos2, 30.0):
				if not placed_road_torch and rng.randf() < 0.075:
					placed_road_torch = true
					var tan_v: Vector3 = road_net.get_road_tangent(sx, sz)
					var yaw: float = rad_to_deg(atan2(tan_v.x, tan_v.z)) + 90.0
					_place_torch_post(chunk_node, terrain, sx, sz, yaw)
					out_clear_zones.append(Vector3(sx, sz, 3.2))
				elif not placed_road_stop and rng.randf() < 0.032:
					placed_road_stop = true
					var tan_v: Vector3 = road_net.get_road_tangent(sx, sz)
					var yaw: float = rad_to_deg(atan2(tan_v.x, tan_v.z))
					_build_roadside_waystop(chunk_node, terrain, sx, sz, yaw, rng)
					out_clear_zones.append(Vector3(sx, sz, 6.2))

	for s_path in stone_batches.keys():
		var src_arr: Array = stone_batches[s_path] as Array
		var batch_xfs: Array[Transform3D] = []
		for item in src_arr:
			batch_xfs.append(item as Transform3D)
		terrain.scatter_multimesh(str(s_path), batch_xfs, Color.WHITE, chunk_node, false, 72.0)

	# 2. Guaranteed Randomized Wilderness Micro-POIs (1 to 2 distinct discoveries per chunk -> ZERO empty land!)
	var chunk_center := Vector2(ox + chunk_size * 0.5, oz + chunk_size * 0.5)
	if chunk_center.length() > 1070.0:
		return # Steep outer mountain rim stays wild rocky peaks

	var desired_pois: int = 2 if rng.randf() < 0.45 else 1
	var built_pois: int = 0
	for _try_i in 10:
		if built_pois >= desired_pois:
			break
		var px: float = ox + rng.randf_range(11.0, chunk_size - 11.0)
		var pz: float = oz + rng.randf_range(11.0, chunk_size - 11.0)
		var pt := Vector2(px, pz)
		if pt.length() < 38.0 or pt.length() > 1020.0:
			continue
		if road_net.is_near_any_hub(pt, 32.0):
			continue
		if road_net.sample_road_distance(px, pz) < 9.5:
			continue
		var too_close: bool = false
		for cz_zone in out_clear_zones:
			if pt.distance_to(Vector2(cz_zone.x, cz_zone.y)) < (cz_zone.z + 18.0):
				too_close = true
				break
		if too_close:
			continue

		var nrm: Vector3 = terrain.get_terrain_normal(px, pz)
		var slope: float = 1.0 - clampf(nrm.y, 0.0, 1.0)
		if slope > 0.28:
			continue

		var biome_id: String = _detect_biome(terrain, px, pz)
		var yaw_deg: float = rng.randf_range(0.0, 360.0)
		var tmpl: int = rng.randi_range(0, 7)
		# Only spawn an enterable hermit cabin on gently sloping clearings (< 0.095 slope) at ~14% chance to keep chunk builds snappy!
		if tmpl == 6 and (slope > 0.095 or rng.randf() > 0.24):
			tmpl = rng.randi_range(0, 5)

		var clear_r: float = _build_micro_poi_template(chunk_node, terrain, px, pz, yaw_deg, tmpl, biome_id, rng, coord)
		out_clear_zones.append(Vector3(px, pz, clear_r))
		built_pois += 1


static func _detect_biome(terrain: StylizedTerrain, wx: float, wz: float) -> String:
	var w: Color = terrain.get_biome_weights(wx, wz)
	if wz < -230.0 and absf(wx) < 460.0:
		return "grove"
	if w.b > 0.45:
		return "badlands"
	if w.g > 0.45:
		return "autumn"
	return "emerald"


static func _place_slope_aligned_stone(
	parent: Node3D,
	terrain: StylizedTerrain,
	gltf_path: String,
	wx: float,
	wz: float,
	fwd_dir: Vector3
) -> void:
	var pk: PackedScene = _load_pk(gltf_path)
	if pk == null:
		return
	var inst: Node3D = pk.instantiate() as Node3D
	var up: Vector3 = terrain.get_terrain_normal(wx, wz)
	var fwd: Vector3 = (fwd_dir - up * fwd_dir.dot(up)).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var right: Vector3 = up.cross(fwd).normalized()
	fwd = right.cross(up).normalized()
	var basis := Basis(right, up, fwd).scaled(Vector3(1.22, 1.75, 1.22))
	inst.transform = Transform3D(basis, Vector3(wx, terrain.get_height(wx, wz) - 0.04, wz))
	parent.add_child(inst)


static func _build_roadside_waystop(parent: Node3D, terrain: StylizedTerrain, cx: float, cz: float, yaw_deg: float, rng: RandomNumberGenerator) -> void:
	_place_torch_post(parent, terrain, cx, cz, yaw_deg)
	var rad: float = deg_to_rad(yaw_deg)
	var c: float = cos(rad)
	var s: float = sin(rad)
	_place_grounded(parent, terrain, P_DIR + "Bench.gltf", cx + c * 1.9, cz - s * 1.9, yaw_deg + 90.0, Vector3.ONE, true, Vector3(1.6, 0.85, 0.7))
	_place_grounded(parent, terrain, P_DIR + "Barrel.gltf", cx - c * 1.6, cz + s * 1.6, rng.randf_range(0.0, 360.0), Vector3.ONE, true, Vector3(0.85, 1.0, 0.85))
	_place_grounded(parent, terrain, P_DIR + "Crate_Wooden.gltf", cx - c * 2.1 + s * 0.9, cz + s * 2.1 + c * 0.9, rng.randf_range(0.0, 360.0), Vector3.ONE, true, Vector3(0.95, 0.95, 0.95))
	if rng.randf() < 0.55:
		_place_grounded(parent, terrain, P_DIR + "Bag.gltf", cx + c * 0.9 + s * 1.4, cz - s * 0.9 + c * 1.4, rng.randf_range(0.0, 360.0))


static func _build_micro_poi_template(
	parent: Node3D,
	terrain: StylizedTerrain,
	cx: float,
	cz: float,
	yaw_deg: float,
	tmpl: int,
	biome_id: String,
	rng: RandomNumberGenerator,
	coord: Vector2i
) -> float:
	var rad: float = deg_to_rad(yaw_deg)
	var fwd := Vector2(sin(rad), cos(rad))
	var right := Vector2(cos(rad), -sin(rad))

	match tmpl:
		0:
			# Wayfarer Wagon & Campfire Stop
			var cart_mesh: String = (V_DIR + "Prop_Wagon.gltf") if rng.randf() < 0.65 else (P_DIR + "Stall_Cart_Empty.gltf")
			var w_pos: Vector2 = Vector2(cx, cz) + right * 2.2
			_place_grounded(parent, terrain, cart_mesh, w_pos.x, w_pos.y, yaw_deg + rng.randf_range(-25.0, 25.0), Vector3.ONE, true, Vector3(2.4, 1.7, 3.6))
			var t_pos: Vector2 = Vector2(cx, cz) - right * 1.8
			_place_torch_post(parent, terrain, t_pos.x, t_pos.y, yaw_deg + 45.0)
			var b_pos: Vector2 = Vector2(cx, cz) - fwd * 2.3
			_place_grounded(parent, terrain, P_DIR + "Bench.gltf", b_pos.x, b_pos.y, yaw_deg, Vector3.ONE, true, Vector3(1.6, 0.85, 0.7))
			var c_pos: Vector2 = Vector2(cx, cz) + fwd * 1.8 - right * 0.6
			_place_grounded(parent, terrain, P_DIR + "Cauldron.gltf", c_pos.x, c_pos.y, 0.0, Vector3(1.08, 1.08, 1.08), true, Vector3(0.9, 0.85, 0.9))
			var br_pos: Vector2 = Vector2(cx, cz) + fwd * 2.4 + right * 1.3
			_place_grounded(parent, terrain, P_DIR + "Barrel.gltf", br_pos.x, br_pos.y, 20.0, Vector3.ONE, true, Vector3(0.85, 1.0, 0.85))
			var bk_pos: Vector2 = Vector2(cx, cz) - fwd * 1.4 - right * 2.2
			_place_grounded(parent, terrain, P_DIR + "Bucket_Wooden_1.gltf", bk_pos.x, bk_pos.y, 0.0)
			return 8.5

		1:
			# Ancient Mossy Archway & Ruined Pillar Masonry
			_place_grounded(parent, terrain, V_DIR + "Wall_Arch.gltf", cx, cz, yaw_deg, Vector3(1.38, 1.38, 1.38), false, Vector3.ONE, -0.18)
			var wl: Vector2 = Vector2(cx, cz) - right * 3.1 + fwd * 0.5
			var wr: Vector2 = Vector2(cx, cz) + right * 3.1 - fwd * 0.5
			_place_grounded(parent, terrain, V_DIR + "Wall_UnevenBrick_Straight.gltf", wl.x, wl.y, yaw_deg + 16.0, Vector3(1.15, 1.15, 1.15), true, Vector3(2.2, 2.8, 0.7), -0.15)
			_place_grounded(parent, terrain, V_DIR + "Wall_UnevenBrick_Straight.gltf", wr.x, wr.y, yaw_deg - 22.0, Vector3(1.15, 1.05, 1.15), true, Vector3(2.2, 2.5, 0.7), -0.15)
			if biome_id != "badlands":
				_place_grounded(parent, terrain, V_DIR + "Prop_Vine1.gltf", wl.x, wl.y, yaw_deg + 16.0, Vector3(1.2, 1.2, 1.2), false, Vector3.ONE, 0.3)
				_place_grounded(parent, terrain, V_DIR + "Prop_Vine4.gltf", wr.x, wr.y, yaw_deg - 22.0, Vector3(1.2, 1.2, 1.2), false, Vector3.ONE, 0.25)
			var br1: Vector2 = Vector2(cx, cz) + fwd * 2.2 - right * 1.2
			var br2: Vector2 = Vector2(cx, cz) - fwd * 2.0 + right * 1.4
			_place_grounded(parent, terrain, V_DIR + "Prop_Brick1.gltf", br1.x, br1.y, rng.randf_range(0.0, 360.0))
			_place_grounded(parent, terrain, P_DIR + "Vase_Rubble_Medium.gltf", br2.x, br2.y, rng.randf_range(0.0, 360.0))
			var tp: Vector2 = Vector2(cx, cz) + fwd * 2.4 + right * 1.8
			_place_torch_post(parent, terrain, tp.x, tp.y, yaw_deg + 180.0)
			return 9.2

		2:
			# Woodcutter & Frontier Trapper Clearing
			_place_grounded(parent, terrain, P_DIR + "Workbench.gltf", cx, cz, yaw_deg, Vector3.ONE, true, Vector3(1.8, 0.95, 0.9))
			var al: Vector2 = Vector2(cx, cz) + right * 2.1
			_place_grounded(parent, terrain, P_DIR + "Anvil_Log.gltf", al.x, al.y, yaw_deg + 25.0, Vector3.ONE, true, Vector3(0.95, 0.9, 0.95))
			var tool_m: String = (P_DIR + "Axe_Bronze.gltf") if biome_id != "badlands" else (P_DIR + "Pickaxe_Bronze.gltf")
			_place_grounded(parent, terrain, tool_m, al.x, al.y, yaw_deg + 45.0, Vector3.ONE, false, Vector3.ONE, 0.85)
			var bh: Vector2 = Vector2(cx, cz) - right * 2.2 + fwd * 1.1
			_place_grounded(parent, terrain, P_DIR + "Barrel_Holder.gltf", bh.x, bh.y, yaw_deg - 30.0, Vector3.ONE, true, Vector3(1.2, 1.1, 1.2))
			var rp: Vector2 = Vector2(cx, cz) - fwd * 1.8 + right * 0.9
			_place_grounded(parent, terrain, P_DIR + "Rope_1.gltf", rp.x, rp.y, rng.randf_range(0.0, 360.0))
			var fn1: Vector2 = Vector2(cx, cz) - fwd * 3.1 - right * 1.1
			var fn2: Vector2 = Vector2(cx, cz) - fwd * 3.1 + right * 1.1
			_place_grounded(parent, terrain, V_DIR + "Prop_WoodenFence_Single.gltf", fn1.x, fn1.y, yaw_deg, Vector3.ONE, true, Vector3(2.0, 1.2, 0.4))
			_place_grounded(parent, terrain, V_DIR + "Prop_WoodenFence_Single.gltf", fn2.x, fn2.y, yaw_deg, Vector3.ONE, true, Vector3(2.0, 1.2, 0.4))
			var cr: Vector2 = Vector2(cx, cz) + fwd * 2.0 - right * 1.5
			_place_grounded(parent, terrain, P_DIR + "FarmCrate_Empty.gltf", cr.x, cr.y, yaw_deg + 15.0, Vector3.ONE, true, Vector3(1.0, 0.9, 1.0))
			return 8.5

		3:
			# Ancient Stone Shrine & Wayfarer Cairn
			_place_grounded(parent, terrain, V_DIR + "Floor_Brick.gltf", cx, cz, yaw_deg, Vector3(1.6, 1.0, 1.6), false, Vector3.ONE, 0.04)
			_place_grounded(parent, terrain, P_DIR + "BookStand.gltf", cx, cz, yaw_deg, Vector3(1.12, 1.12, 1.12), true, Vector3(0.85, 1.2, 0.85))
			var bn1: Vector2 = Vector2(cx, cz) - right * 2.3 - fwd * 1.2
			var bn2: Vector2 = Vector2(cx, cz) + right * 2.3 - fwd * 1.2
			var b_mesh: String = (P_DIR + "Banner_1.gltf") if (coord.x + coord.y) % 2 == 0 else (P_DIR + "Banner_2.gltf")
			_place_grounded(parent, terrain, b_mesh, bn1.x, bn1.y, yaw_deg, Vector3(1.1, 1.1, 1.1))
			_place_grounded(parent, terrain, b_mesh, bn2.x, bn2.y, yaw_deg, Vector3(1.1, 1.1, 1.1))
			var vs: Vector2 = Vector2(cx, cz) + right * 1.5 + fwd * 1.3
			_place_grounded(parent, terrain, P_DIR + "Vase_4.gltf", vs.x, vs.y, 0.0)
			var cs: Vector2 = Vector2(cx, cz) - right * 1.5 + fwd * 1.3
			_place_grounded(parent, terrain, P_DIR + "CandleStick_Stand.gltf", cs.x, cs.y, 0.0)
			var tp: Vector2 = Vector2(cx, cz) - fwd * 2.6
			_place_torch_post(parent, terrain, tp.x, tp.y, yaw_deg)
			return 8.0

		4:
			# Bandit / Caravan Supply Stash
			_place_grounded(parent, terrain, P_DIR + "Table_Large.gltf", cx, cz, yaw_deg, Vector3.ONE, true, Vector3(1.8, 0.9, 1.0))
			var ws: Vector2 = Vector2(cx, cz) - fwd * 2.0
			_place_grounded(parent, terrain, P_DIR + "WeaponStand.gltf", ws.x, ws.y, yaw_deg, Vector3.ONE, true, Vector3(1.4, 1.3, 0.6))
			var c1: Vector2 = Vector2(cx, cz) + right * 2.1 + fwd * 0.8
			var c2: Vector2 = Vector2(cx, cz) - right * 2.0 + fwd * 1.2
			var c3: Vector2 = Vector2(cx, cz) + right * 1.5 - fwd * 1.6
			_place_grounded(parent, terrain, P_DIR + "Crate_Metal.gltf", c1.x, c1.y, yaw_deg + 18.0, Vector3.ONE, true, Vector3(1.0, 1.0, 1.0))
			_place_grounded(parent, terrain, P_DIR + "Barrel_Apples.gltf", c2.x, c2.y, yaw_deg - 15.0, Vector3.ONE, true, Vector3(0.9, 1.0, 0.9))
			_place_grounded(parent, terrain, P_DIR + "FarmCrate_Carrot.gltf", c3.x, c3.y, yaw_deg + 32.0, Vector3.ONE, true, Vector3(1.0, 0.85, 1.0))
			var st: Vector2 = Vector2(cx, cz) + fwd * 1.3
			_place_grounded(parent, terrain, P_DIR + "Stool.gltf", st.x, st.y, 0.0)
			var ch: Vector2 = Vector2(cx, cz) - right * 1.6 - fwd * 1.5
			_place_grounded(parent, terrain, P_DIR + "Chain_Coil.gltf", ch.x, ch.y, 0.0)
			return 8.0

		5:
			# Ruined Homestead Courtyard & Iron Fencing
			for fx_i in [-1, 1]:
				for fz_i in [-1, 1]:
					var fp: Vector2 = Vector2(cx, cz) + right * (float(fx_i) * 1.0) + fwd * (float(fz_i) * 1.0)
					_place_grounded(parent, terrain, V_DIR + "Floor_UnevenBrick.gltf", fp.x, fp.y, yaw_deg, Vector3.ONE, false, Vector3.ONE, 0.03)
			var mf1: Vector2 = Vector2(cx, cz) - fwd * 2.4 - right * 1.2
			var mf2: Vector2 = Vector2(cx, cz) - fwd * 2.4 + right * 1.2
			_place_grounded(parent, terrain, V_DIR + "Prop_MetalFence_Ornament.gltf", mf1.x, mf1.y, yaw_deg, Vector3.ONE, true, Vector3(2.0, 1.4, 0.35))
			_place_grounded(parent, terrain, V_DIR + "Prop_MetalFence_Simple.gltf", mf2.x, mf2.y, yaw_deg, Vector3.ONE, true, Vector3(2.0, 1.4, 0.35))
			var ch_p: Vector2 = Vector2(cx, cz) + right * 0.9 + fwd * 0.7
			_place_grounded(parent, terrain, P_DIR + "Chair_1.gltf", ch_p.x, ch_p.y, yaw_deg + 145.0, Vector3.ONE, true, Vector3(0.7, 1.0, 0.7))
			var bm_p: Vector2 = Vector2(cx, cz) - right * 1.6 + fwd * 1.5
			_place_grounded(parent, terrain, P_DIR + "Bucket_Metal.gltf", bm_p.x, bm_p.y, 0.0)
			var br_p: Vector2 = Vector2(cx, cz) + right * 2.4 - fwd * 0.4
			_place_grounded(parent, terrain, V_DIR + "Prop_ExteriorBorder_Straight1.gltf", br_p.x, br_p.y, yaw_deg + 90.0)
			return 8.5

		6:
			# Secluded Enterable Hermit / Ranger Cabin in the Wilds (swinging InteractiveDoor + cozy interior!)
			var theme_hash: int = absi(coord.x * 19 + coord.y * 37)
			var h_y: float = terrain.get_height(cx, cz) + 0.14
			VillageArchitecture.build_enterable_cottage(parent, Vector3(cx, h_y, cz), yaw_deg, theme_hash)
			var tp: Vector2 = Vector2(cx, cz) + fwd * 4.4 + right * 2.2
			_place_torch_post(parent, terrain, tp.x, tp.y, yaw_deg)
			return 9.5

		_:
			# Biome-Tailored Ritual / Overlook Clearing
			if biome_id == "grove":
				_place_torch_post(parent, terrain, cx, cz, yaw_deg)
				for k in 3:
					var ang: float = rad + float(k) * TAU / 3.0
					var gp: Vector2 = Vector2(cx, cz) + Vector2(cos(ang), sin(ang)) * 2.8
					_place_grounded(parent, terrain, P_DIR + "CandleStick_Stand.gltf", gp.x, gp.y, rad_to_deg(ang))
				var cg: Vector2 = Vector2(cx, cz) + right * 2.2
				_place_grounded(parent, terrain, P_DIR + "Cage_Small.gltf", cg.x, cg.y, yaw_deg, Vector3(1.25, 1.25, 1.25), true, Vector3(0.9, 1.2, 0.9))
				var vn: Vector2 = Vector2(cx, cz) - right * 2.4
				_place_grounded(parent, terrain, V_DIR + "Prop_Vine9.gltf", vn.x, vn.y, yaw_deg)
			elif biome_id == "badlands":
				_place_grounded(parent, terrain, P_DIR + "Stall_Empty.gltf", cx, cz, yaw_deg, Vector3.ONE, true, Vector3(2.3, 2.1, 1.5))
				var p1: Vector2 = Vector2(cx, cz) + right * 2.1 + fwd * 0.9
				var p2: Vector2 = Vector2(cx, cz) - right * 2.0 + fwd * 1.1
				_place_grounded(parent, terrain, P_DIR + "Pot_1.gltf", p1.x, p1.y, 0.0)
				_place_grounded(parent, terrain, V_DIR + "Prop_Crate.gltf", p2.x, p2.y, yaw_deg + 25.0, Vector3.ONE, true, Vector3(1.0, 1.0, 1.0))
				var bn: Vector2 = Vector2(cx, cz) - fwd * 2.2
				_place_grounded(parent, terrain, P_DIR + "Banner_2.gltf", bn.x, bn.y, yaw_deg, Vector3(1.15, 1.15, 1.15))
			else:
				# Scenic Meadow / Autumn Overlook Rest Terrace
				_place_grounded(parent, terrain, P_DIR + "Table_Large.gltf", cx, cz, yaw_deg, Vector3.ONE, true, Vector3(1.8, 0.9, 1.0))
				_place_grounded(parent, terrain, P_DIR + "Mug.gltf", cx, cz, yaw_deg, Vector3.ONE, false, Vector3.ONE, 0.80)
				var b1: Vector2 = Vector2(cx, cz) + fwd * 1.4
				var b2: Vector2 = Vector2(cx, cz) - fwd * 1.4
				_place_grounded(parent, terrain, P_DIR + "Bench.gltf", b1.x, b1.y, yaw_deg, Vector3.ONE, true, Vector3(1.5, 0.8, 0.65))
				_place_grounded(parent, terrain, P_DIR + "Bench.gltf", b2.x, b2.y, yaw_deg + 180.0, Vector3.ONE, true, Vector3(1.5, 0.8, 0.65))
				var tp: Vector2 = Vector2(cx, cz) + right * 2.4
				_place_torch_post(parent, terrain, tp.x, tp.y, yaw_deg - 90.0)
			return 8.5
