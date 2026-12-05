class_name VillageArchitecture
extends RefCounted
## Modular Medieval Village & Fantasy Props architectural builder.
## Constructs enterable houses with swinging InteractiveDoor entrances, furnished cozy interiors,
## a 2-story walkable Guildhall Tavern with interior stairs & balconies, and frontier landmarks
## utilizing 100% of Fantasy Props MegaKit (107/107) and Medieval Village MegaKit (202/202)!

const V_DIR := "res://assets/models/village/"
const P_DIR := "res://assets/models/props/"

static var _packed_cache: Dictionary = {}

const DOOR_STYLES: Array[Dictionary] = [
	{"wall": "Wall_Plaster_Door_Round.gltf", "frame": "DoorFrame_Round_WoodDark.gltf", "door": "Door_1_Round.gltf", "title": "Ranger Cottage Door"},
	{"wall": "Wall_Plaster_Door_Flat.gltf", "frame": "DoorFrame_Flat_WoodDark.gltf", "door": "Door_1_Flat.gltf", "title": "Herbalist Study Door"},
	{"wall": "Wall_Plaster_Door_RoundInset.gltf", "frame": "DoorFrame_Round_Brick.gltf", "door": "Door_2_Round.gltf", "title": "Farmhouse Door"},
	{"wall": "Wall_UnevenBrick_Door_Flat.gltf", "frame": "DoorFrame_Flat_Brick.gltf", "door": "Door_2_Flat.gltf", "title": "Craftsman Door"},
	{"wall": "Wall_UnevenBrick_Door_Round.gltf", "frame": "DoorFrame_Round_WoodDark.gltf", "door": "Door_4_Round.gltf", "title": "Waystation Door"},
	{"wall": "Wall_Plaster_Door_Flat.gltf", "frame": "DoorFrame_Flat_Brick.gltf", "door": "Door_4_Flat.gltf", "title": "Millhouse Door"},
	{"wall": "Wall_Plaster_Door_Round.gltf", "frame": "DoorFrame_Round_Brick.gltf", "door": "Door_8_Round.gltf", "title": "Tavern Door"},
	{"wall": "Wall_UnevenBrick_Door_Flat.gltf", "frame": "DoorFrame_Flat_WoodDark.gltf", "door": "Door_8_Flat.gltf", "title": "Manor Door"},
]


static func _load_pk(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk


static func _put(parent: Node3D, full_path: String, pos: Vector3, yaw_deg: float = 0.0, sc: Vector3 = Vector3.ONE) -> Node3D:
	var pk: PackedScene = _load_pk(full_path)
	if pk == null:
		return null
	var inst: Node3D = pk.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = sc
	parent.add_child(inst)
	return inst


static func _apply_mesh_perf(node: Node, vis_end: float, cast_shadows: bool) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = clampf(vis_end * 0.16, 4.0, 22.0)
		mi.set_meta("tight_vis_range", vis_end)
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_mesh_perf(child, vis_end, cast_shadows)


static func _v(parent: Node3D, fname: String, pos: Vector3, yaw_deg: float = 0.0, sc: Vector3 = Vector3.ONE) -> Node3D:
	var inst: Node3D = _put(parent, V_DIR + fname, pos, yaw_deg, sc)
	var no_shadow: bool = fname.begins_with("Floor_") or fname.begins_with("HoleCover_") or fname.begins_with("Prop_Brick") or fname.begins_with("Prop_Vine") or fname.begins_with("Corner_Interior")
	var v_end: float = 68.0 if no_shadow else 210.0
	_apply_mesh_perf(inst, v_end, not no_shadow)
	return inst


static func _p(parent: Node3D, fname: String, pos: Vector3, yaw_deg: float = 0.0, sc: Vector3 = Vector3.ONE) -> Node3D:
	var inst: Node3D = _put(parent, P_DIR + fname, pos, yaw_deg, sc)
	# Interior props & small wall lanterns never need long-range draw calls or shadow-map passes!
	var is_exterior_lantern: bool = fname == "Lantern_Wall.gltf"
	var v_end: float = 75.0 if is_exterior_lantern else 26.0
	_apply_mesh_perf(inst, v_end, false)
	return inst


static func _add_box_col(body: StaticBody3D, pos: Vector3, sz: Vector3, rot_x_deg: float = 0.0) -> void:
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	col.position = pos
	if absf(rot_x_deg) > 0.01:
		col.rotation_degrees.x = rot_x_deg
	body.add_child(col)


static func _add_interior_light(parent: Node3D, pos: Vector3, energy: float = 1.65, rng: float = 8.5) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.78, 0.44)
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18.0
	l.distance_fade_length = 10.0
	parent.add_child(l)


## Builds a real, walkable, furnished 6m x 6m Medieval Cottage with a swinging InteractiveDoor!
static func build_enterable_cottage(parent: Node3D, origin: Vector3, yaw_deg: float, theme_idx: int = 0) -> Node3D:
	var cottage := Node3D.new()
	cottage.name = "EnterableCottage_%d" % theme_idx
	cottage.position = origin
	cottage.rotation_degrees.y = yaw_deg
	parent.add_child(cottage)

	# Stone foundation plinth sitting cleanly under the floor (never pokes through the interior floor!)
	var plinth := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(6.2, 1.3, 6.2)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.38, 0.36, 0.34)
	pmat.roughness = 0.95
	pbox.material = pmat
	plinth.mesh = pbox
	plinth.position = Vector3(0.0, -0.66, 0.0)
	cottage.add_child(plinth)

	# 3x3 Walkable Wooden Interior Floor (varied light/dark wood!)
	var floor_tile: String = "Floor_WoodLight.gltf" if (theme_idx % 2 == 1) else "Floor_WoodDark.gltf"
	for fx in [-2.0, 0.0, 2.0]:
		for fz in [-2.0, 0.0, 2.0]:
			_v(cottage, floor_tile, Vector3(fx, 0.02, fz), 0.0)

	# Varied Entrance Doorway + Swinging InteractiveDoor (opens cleanly INWARD into the room!)
	var dstyle: Dictionary = DOOR_STYLES[theme_idx % DOOR_STYLES.size()]
	_v(cottage, str(dstyle["wall"]), Vector3(0.0, 0.0, 3.0), 0.0)
	_v(cottage, str(dstyle["frame"]), Vector3(0.0, 0.0, 3.0), 0.0)
	var door := InteractiveDoor.new()
	door.position = Vector3(0.0, 0.0, 3.0)
	cottage.add_child(door)
	door.configure(str(dstyle["door"]), str(dstyle["title"]), 102.0)

	# Front Left & Right Windows (varied round/flat/thin & open/closed shutters)
	if theme_idx % 3 == 0:
		_v(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Wide_Round1.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Wide_Round_Open.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Wall_Plaster_Window_Wide_Round.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Wide_Round1.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Wide_Round_Closed.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	elif theme_idx % 3 == 1:
		_v(cottage, "Wall_Plaster_Window_Wide_Flat.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Wide_Flat1.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Wide_Flat_Open.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Wall_Plaster_Window_Wide_Flat2.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Wide_Flat1.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Wide_Flat_Closed.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
	else:
		_v(cottage, "Wall_Plaster_Window_Thin_Round.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Thin_Round1.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Thin_Round_Open.gltf", Vector3(-2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Wall_UnevenBrick_Window_Thin_Round.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "Window_Thin_Round1.gltf", Vector3(2.0, 0.0, 3.0), 0.0)
		_v(cottage, "WindowShutters_Thin_Round_Closed.gltf", Vector3(2.0, 0.0, 3.0), 0.0)

	_p(cottage, "Lantern_Wall.gltf", Vector3(0.92, 1.75, 3.08), 0.0, Vector3(0.65, 0.65, 0.65))

	# Back, Left & Right Walls
	_v(cottage, "Wall_Plaster_Straight_L.gltf", Vector3(-2.0, 0.0, -3.0), 180.0)
	_v(cottage, "Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(0.0, 0.0, -3.0), 180.0)
	_v(cottage, "Window_Wide_Round1.gltf", Vector3(0.0, 0.0, -3.0), 180.0)
	_v(cottage, "Wall_Plaster_Straight_R.gltf", Vector3(2.0, 0.0, -3.0), 180.0)

	_v(cottage, "Wall_Plaster_Straight_Base.gltf", Vector3(-3.0, 0.0, -2.0), -90.0)
	_v(cottage, "Wall_UnevenBrick_Window_Wide_Flat.gltf", Vector3(-3.0, 0.0, 0.0), -90.0)
	_v(cottage, "Window_Wide_Flat1.gltf", Vector3(-3.0, 0.0, 0.0), -90.0)
	_v(cottage, "Wall_Plaster_WoodGrid.gltf", Vector3(-3.0, 0.0, 2.0), -90.0)

	_v(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -2.0), 90.0)
	_v(cottage, "Wall_UnevenBrick_Straight.gltf", Vector3(3.0, 0.0, 0.0), 90.0)
	_v(cottage, "Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, 2.0), 90.0)

	# Corners (Exterior + Interior trim!)
	var corner_mesh: String = "Corner_Exterior_Brick.gltf" if (theme_idx % 2 == 1) else "Corner_Exterior_Wood.gltf"
	_v(cottage, corner_mesh, Vector3(-3.0, 0.0, 3.0), 0.0)
	_v(cottage, corner_mesh, Vector3(3.0, 0.0, 3.0), 90.0)
	_v(cottage, corner_mesh, Vector3(-3.0, 0.0, -3.0), -90.0)
	_v(cottage, corner_mesh, Vector3(3.0, 0.0, -3.0), 180.0)
	_v(cottage, "Corner_Interior_Small.gltf", Vector3(-2.85, 0.0, -2.85), 0.0)
	_v(cottage, "Corner_Interior_Big.gltf", Vector3(2.85, 0.0, -2.85), 90.0)

	# Roof + Gables + Chimney
	_v(cottage, "Roof_RoundTiles_6x6.gltf", Vector3(0.0, 3.0, 0.0), 0.0)
	_v(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, 2.95), 0.0)
	_v(cottage, "Roof_Front_Brick6.gltf", Vector3(0.0, 3.0, -2.95), 180.0)
	var chim: String = "Prop_Chimney2.gltf" if (theme_idx % 2 == 1) else "Prop_Chimney.gltf"
	_v(cottage, chim, Vector3(1.8, 4.4, -1.0), 0.0)
	_v(cottage, "Prop_Vine2.gltf", Vector3(-2.98, 0.2, 1.5), -90.0)

	# Hanging Chandelier & Warm Interior Lighting
	_p(cottage, "Chandelier.gltf", Vector3(0.0, 2.55, 0.0), 0.0, Vector3(0.95, 0.95, 0.95))
	_add_interior_light(cottage, Vector3(0.0, 2.25, 0.0), 1.85, 8.5)

	# Cozy Walkable Interior Furniture (4 distinct themes using ALL remaining Fantasy Props!)
	_furnish_cottage_interior(cottage, theme_idx % 4)

	# Precise Walkable Perimeter Wall & Floor Colliders (leaves 1.35m x 2.35m doorway open!)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_add_box_col(body, Vector3(0.0, -0.14, 0.0), Vector3(6.2, 0.30, 6.2))    # Floor
	_add_box_col(body, Vector3(0.0, 3.15, 0.0), Vector3(6.2, 0.35, 6.2))     # Ceiling
	_add_box_col(body, Vector3(0.0, 1.55, -3.02), Vector3(6.2, 3.1, 0.32))   # Back wall
	_add_box_col(body, Vector3(-3.02, 1.55, 0.0), Vector3(0.32, 3.1, 6.2))   # Left wall
	_add_box_col(body, Vector3(3.02, 1.55, 0.0), Vector3(0.32, 3.1, 6.2))    # Right wall
	_add_box_col(body, Vector3(-1.85, 1.55, 3.02), Vector3(2.45, 3.1, 0.32)) # Front-left wall
	_add_box_col(body, Vector3(1.85, 1.55, 3.02), Vector3(2.45, 3.1, 0.32))  # Front-right wall
	_add_box_col(body, Vector3(0.0, 2.75, 3.02), Vector3(1.45, 0.72, 0.32))  # Door lintel
	cottage.add_child(body)
	return cottage


static func _furnish_cottage_interior(cottage: Node3D, theme_idx: int) -> void:
	if theme_idx == 0:
		# Ranger Quarters: Cozy bed, full dining table with silverware, bookcase & keys
		_p(cottage, "Bed_Twin1.gltf", Vector3(-1.85, 0.04, -1.75), 90.0)
		_p(cottage, "Nightstand_Shelf.gltf", Vector3(-2.35, 0.04, -0.35), 90.0)
		_p(cottage, "CandleStick.gltf", Vector3(-2.35, 0.80, -0.35), 0.0)
		_p(cottage, "Candle_2.gltf", Vector3(-2.20, 0.80, -0.25), 0.0)
		_p(cottage, "Bookcase_2.gltf", Vector3(2.25, 0.04, -1.85), -90.0)
		_p(cottage, "BookGroup_Medium_1.gltf", Vector3(2.15, 0.85, -1.85), -90.0)
		_p(cottage, "BookGroup_Medium_2.gltf", Vector3(2.15, 1.35, -1.65), -90.0)
		_p(cottage, "BookGroup_Medium_3.gltf", Vector3(2.15, 1.35, -2.05), -90.0)
		_p(cottage, "Book_Stack_1.gltf", Vector3(1.95, 0.04, -0.75), 20.0)
		_p(cottage, "Table_Large.gltf", Vector3(1.40, 0.04, 1.10), 0.0)
		_p(cottage, "Chair_1.gltf", Vector3(0.45, 0.04, 1.10), 90.0)
		_p(cottage, "Table_Plate.gltf", Vector3(1.25, 0.82, 1.10), 0.0)
		_p(cottage, "Table_Fork.gltf", Vector3(1.05, 0.82, 1.10), 0.0)
		_p(cottage, "Table_Knife.gltf", Vector3(1.45, 0.82, 1.10), 0.0)
		_p(cottage, "Table_Spoon.gltf", Vector3(1.52, 0.82, 1.05), 0.0)
		_p(cottage, "Mug.gltf", Vector3(1.60, 0.82, 0.85), 25.0)
		_p(cottage, "Key_Gold.gltf", Vector3(1.20, 0.83, 0.78), 35.0)
		_p(cottage, "Peg_Rack.gltf", Vector3(-2.82, 1.55, 1.15), 90.0)
	elif theme_idx == 1:
		# Apothecary & Arcane Study: Alchemy shelves, potions, scrolls, books & candle stands
		_p(cottage, "Shelf_Arch.gltf", Vector3(-2.30, 0.04, -1.80), 90.0)
		_p(cottage, "Shelf_Simple.gltf", Vector3(0.0, 0.04, -2.40), 0.0)
		_p(cottage, "Shelf_Small_Bottles.gltf", Vector3(2.35, 0.04, -1.40), -90.0)
		_p(cottage, "SmallBottle.gltf", Vector3(-0.35, 0.92, -2.35), 0.0)
		_p(cottage, "SmallBottles_1.gltf", Vector3(0.30, 0.92, -2.35), 15.0)
		_p(cottage, "Workbench_Drawers.gltf", Vector3(1.65, 0.04, 0.75), -90.0)
		_p(cottage, "BookStand.gltf", Vector3(-1.55, 0.04, 0.75), 45.0)
		_p(cottage, "Book_Simplified_Single.gltf", Vector3(1.60, 0.90, 0.55), 15.0)
		_p(cottage, "BookGroup_Small_1.gltf", Vector3(-2.22, 0.95, -1.80), 90.0)
		_p(cottage, "BookGroup_Small_2.gltf", Vector3(-2.22, 1.45, -1.65), 90.0)
		_p(cottage, "BookGroup_Small_3.gltf", Vector3(-2.22, 1.45, -1.95), 90.0)
		_p(cottage, "Book_Stack_2.gltf", Vector3(-1.90, 0.04, -0.45), -18.0)
		_p(cottage, "Scroll_2.gltf", Vector3(1.62, 0.91, 0.95), 40.0)
		_p(cottage, "CandleStick_Stand.gltf", Vector3(-2.20, 0.04, 1.85), 0.0)
		_p(cottage, "Pot_1.gltf", Vector3(1.90, 0.04, 2.05), 0.0)
		_p(cottage, "Pot_1_Lid.gltf", Vector3(1.90, 0.45, 2.05), 0.0)
		_p(cottage, "Vase_4.gltf", Vector3(-2.25, 0.04, 2.20), 0.0)
		_p(cottage, "Cage_Small.gltf", Vector3(2.20, 1.95, 1.95), 0.0)
	elif theme_idx == 2:
		# Cozy Frontier Farmhouse: Twin bed, cabinet, buckets, tools, rope & treasure coins
		_p(cottage, "Bed_Twin2.gltf", Vector3(1.75, 0.04, -1.75), -90.0)
		_p(cottage, "Cabinet.gltf", Vector3(-2.20, 0.04, -1.95), 90.0)
		_p(cottage, "Table_Large.gltf", Vector3(-1.45, 0.04, 0.95), 90.0)
		_p(cottage, "Stool.gltf", Vector3(-0.45, 0.04, 0.95), 0.0)
		_p(cottage, "Bucket_Metal.gltf", Vector3(2.15, 0.04, 1.80), 0.0)
		_p(cottage, "FarmCrate_Empty.gltf", Vector3(-2.15, 0.04, 2.15), 25.0)
		_p(cottage, "Chain_Coil.gltf", Vector3(2.20, 0.04, 0.45), 0.0)
		_p(cottage, "Pickaxe_Bronze.gltf", Vector3(2.45, 0.45, -0.35), -70.0)
		_p(cottage, "Rope_2.gltf", Vector3(-2.25, 0.04, -0.55), 0.0)
		_p(cottage, "Rope_3.gltf", Vector3(-2.05, 0.04, -0.15), 40.0)
		_p(cottage, "Coin.gltf", Vector3(-1.40, 0.82, 0.85), 0.0)
		_p(cottage, "Coin_Pile_2.gltf", Vector3(-1.45, 0.82, 1.15), 20.0)
		_p(cottage, "Key_Metal.gltf", Vector3(-1.35, 0.82, 0.65), -30.0)
		_p(cottage, "Crate_Metal.gltf", Vector3(1.95, 0.04, 0.95), 10.0)
	else:
		# Craftsman & Guild Workshop: Banner cloths, drawers, shelves, cart & relic pottery
		_p(cottage, "Workbench_Drawers.gltf", Vector3(-1.95, 0.04, -1.65), 90.0)
		_p(cottage, "Cabinet.gltf", Vector3(2.15, 0.04, -1.80), -90.0)
		_p(cottage, "Bookcase_2.gltf", Vector3(0.0, 0.04, -2.42), 0.0)
		_p(cottage, "Banner_1_Cloth.gltf", Vector3(-2.82, 1.25, 0.85), 90.0)
		_p(cottage, "Banner_2_Cloth.gltf", Vector3(2.82, 1.25, 0.85), -90.0)
		_p(cottage, "Stall_Cart_Empty.gltf", Vector3(1.65, 0.04, 1.45), -135.0, Vector3(0.75, 0.75, 0.75))
		_p(cottage, "Vase_Rubble_Medium.gltf", Vector3(-2.15, 0.04, 1.95), 0.0)
		_p(cottage, "CandleStick_Stand.gltf", Vector3(-1.95, 0.04, 0.15), 0.0)


## Builds the Grand 2-Story Enterable Ashenvale Tavern & Guildhall (walkable upstairs + balconies!)
static func build_enterable_guildhall(parent: Node3D, origin: Vector3, yaw_deg: float) -> Node3D:
	var hall := Node3D.new()
	hall.name = "AshenvaleGuildhall"
	hall.position = origin
	hall.rotation_degrees.y = yaw_deg
	parent.add_child(hall)

	# Foundation Plinth (10.2m x 8.2m)
	var plinth := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(10.2, 1.4, 8.2)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.34, 0.32, 0.30)
	pmat.roughness = 0.95
	pbox.material = pmat
	plinth.mesh = pbox
	plinth.position = Vector3(0.0, -0.71, 0.0)
	hall.add_child(plinth)

	# Ground Floor (5x4 grid: x in [-4,-2,0,2,4], z in [-3,-1,1,3])
	for fx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		for fz in [-3.0, -1.0, 1.0, 3.0]:
			var fmesh: String = "Floor_RedBrick.gltf" if (absf(fx) < 0.5 and fz > 1.5) else "Floor_WoodLight.gltf"
			_v(hall, fmesh, Vector3(fx, 0.02, fz), 0.0)

	# Second Floor (y = 3.0) with clean stairwell opening at x = -4.0, z in [-1.0, +1.0] and spacious top landing at z = -3.0!
	for fx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		for fz in [-3.0, -1.0, 1.0, 3.0]:
			if fx < -3.0 and absf(fz) < 1.5:
				continue # Open stairwell opening!
			_v(hall, "Floor_WoodDark.gltf", Vector3(fx, 3.02, fz), 0.0)
	_v(hall, "Floor_WoodDark_Half1.gltf", Vector3(-4.0, 3.02, 2.0), 0.0)
	_v(hall, "Floor_WoodDark_Half2.gltf", Vector3(-3.0, 3.02, 2.0), 0.0)
	_v(hall, "Floor_WoodDark_Half3.gltf", Vector3(-3.0, 3.02, -2.0), 0.0)
	_v(hall, "HoleCover_90Stairs.gltf", Vector3(-3.0, 3.02, 0.0), 0.0)

	# Walkable Interior Wooden Staircase (x = -3.8, rising along -Z from z=+2.0 y=0.0 up to z=-2.0 y=3.0!)
	_v(hall, "Stair_Interior_Rails.gltf", Vector3(-3.8, 0.02, 2.0), 0.0)

	# Ground Floor Front Wall (+Z = +4.0) with Swinging Interactive Tavern Door!
	_v(hall, "Wall_UnevenBrick_Door_Round.gltf", Vector3(0.0, 0.0, 4.0), 0.0)
	_v(hall, "DoorFrame_Round_Brick.gltf", Vector3(0.0, 0.0, 4.0), 0.0)
	var front_door := InteractiveDoor.new()
	front_door.position = Vector3(0.0, 0.0, 4.0)
	hall.add_child(front_door)
	front_door.configure("Door_8_Round.gltf", "Ashenvale Tavern Door", 104.0)

	for wx in [-4.0, -2.0, 2.0, 4.0]:
		_v(hall, "Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(wx, 0.0, 4.0), 0.0)
		_v(hall, "Window_Wide_Round1.gltf", Vector3(wx, 0.0, 4.0), 0.0)
		_v(hall, "WindowShutters_Wide_Round_Open.gltf", Vector3(wx, 0.0, 4.0), 0.0)
	_p(hall, "Lantern_Wall.gltf", Vector3(-1.1, 1.85, 4.08), 0.0, Vector3(0.7, 0.7, 0.7))
	_p(hall, "Lantern_Wall.gltf", Vector3(1.1, 1.85, 4.08), 0.0, Vector3(0.7, 0.7, 0.7))

	# Ground Floor Back, Left & Right Walls
	for bx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		_v(hall, "Wall_UnevenBrick_Straight.gltf", Vector3(bx, 0.0, -4.0), 180.0)
	for sz in [-3.0, -1.0, 1.0, 3.0]:
		_v(hall, "Wall_UnevenBrick_Straight.gltf", Vector3(-5.0, 0.0, sz), -90.0)
		_v(hall, "Wall_UnevenBrick_Window_Wide_Flat.gltf" if absf(sz) < 1.5 else "Wall_UnevenBrick_Straight.gltf", Vector3(5.0, 0.0, sz), 90.0)

	# Second Floor Walls (y = 3.0) with Front Balcony Door + Overlook Balcony!
	_v(hall, "Wall_Plaster_Door_Flat.gltf", Vector3(0.0, 3.0, 4.0), 0.0)
	_v(hall, "DoorFrame_Flat_WoodDark.gltf", Vector3(0.0, 3.0, 4.0), 0.0)
	var balc_door := InteractiveDoor.new()
	balc_door.position = Vector3(0.0, 3.0, 4.0)
	hall.add_child(balc_door)
	balc_door.configure("Door_8_Flat.gltf", "Balcony Door", 102.0)

	for wx in [-4.0, -2.0, 2.0, 4.0]:
		_v(hall, "Wall_Plaster_Window_Wide_Flat.gltf", Vector3(wx, 3.0, 4.0), 0.0)
		_v(hall, "Window_Wide_Flat1.gltf", Vector3(wx, 3.0, 4.0), 0.0)
		_v(hall, "WindowShutters_Wide_Flat_Open.gltf", Vector3(wx, 3.0, 4.0), 0.0)
	for bx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		_v(hall, "Wall_Plaster_WoodGrid.gltf", Vector3(bx, 3.0, -4.0), 180.0)
	for sz in [-3.0, -1.0, 1.0, 3.0]:
		_v(hall, "Wall_Plaster_Straight.gltf", Vector3(-5.0, 3.0, sz), -90.0)
		if absf(sz) < 1.5:
			_v(hall, "Wall_Plaster_Window_Thin_Round.gltf", Vector3(5.0, 3.0, sz), 90.0)
			_v(hall, "Window_Thin_Flat1.gltf", Vector3(5.0, 3.0, sz), 90.0)
			_v(hall, "WindowShutters_Thin_Flat_Open.gltf" if sz < 0.0 else "WindowShutters_Thin_Flat_Closed.gltf", Vector3(5.0, 3.0, sz), 90.0)
		else:
			_v(hall, "Wall_Plaster_Straight.gltf", Vector3(5.0, 3.0, sz), 90.0)

	# Walkable 2nd-Floor Overlook Balcony (+Z = +5.0)
	for bx in [-2.0, 0.0, 2.0]:
		_v(hall, "Floor_WoodLight.gltf", Vector3(bx, 3.02, 5.0), 0.0)
		_v(hall, "Balcony_Cross_Straight.gltf", Vector3(bx, 3.02, 5.0), 0.0)
	_v(hall, "Balcony_Cross_Corner.gltf", Vector3(-2.0, 3.02, 5.0), -90.0)
	_v(hall, "Balcony_Simple_Corner.gltf", Vector3(2.0, 3.02, 5.0), 90.0)
	_v(hall, "Balcony_Simple_Straight.gltf", Vector3(0.0, 3.02, 5.0), 0.0)
	_v(hall, "Prop_Support.gltf", Vector3(-2.0, 1.4, 4.35), 0.0)
	_v(hall, "Prop_Support.gltf", Vector3(2.0, 1.4, 4.35), 0.0)

	# Corners & Roof (8x10 Round Tile Roof + Dormer + Front Brick8 Gable + Chimneys)
	for cy in [0.0, 3.0]:
		_v(hall, "Corner_ExteriorWide_Brick.gltf" if cy < 1.0 else "Corner_ExteriorWide_Wood.gltf", Vector3(-5.0, cy, 4.0), 0.0)
		_v(hall, "Corner_ExteriorWide_Brick.gltf" if cy < 1.0 else "Corner_ExteriorWide_Wood.gltf", Vector3(5.0, cy, 4.0), 90.0)
		_v(hall, "Corner_ExteriorWide_Brick.gltf" if cy < 1.0 else "Corner_ExteriorWide_Wood.gltf", Vector3(-5.0, cy, -4.0), -90.0)
		_v(hall, "Corner_ExteriorWide_Brick.gltf" if cy < 1.0 else "Corner_ExteriorWide_Wood.gltf", Vector3(5.0, cy, -4.0), 180.0)
	_v(hall, "Corner_Exterior_TopDown.gltf", Vector3(-5.0, 5.8, 4.0), 0.0)
	_v(hall, "Corner_Exterior_TopOnly.gltf", Vector3(5.0, 5.8, 4.0), 90.0)
	_v(hall, "Roof_RoundTiles_8x10.gltf", Vector3(0.0, 6.0, 0.0), 90.0)
	_v(hall, "Roof_Front_Brick8.gltf", Vector3(-4.95, 6.0, 0.0), -90.0)
	_v(hall, "Roof_Front_Brick8.gltf", Vector3(4.95, 6.0, 0.0), 90.0)
	_v(hall, "Roof_Dormer_RoundTile.gltf", Vector3(0.0, 6.4, 3.4), 0.0)
	_v(hall, "Window_Roof_Wide.gltf", Vector3(2.5, 6.4, 3.4), 0.0)
	_v(hall, "Window_Roof_Thin.gltf", Vector3(-2.5, 6.4, 3.4), 0.0)
	_v(hall, "Prop_Chimney.gltf", Vector3(3.2, 7.6, -2.0), 0.0)
	_v(hall, "Prop_Chimney2.gltf", Vector3(-3.2, 7.6, -2.0), 0.0)

	# Warm Tavern Interior Lighting & Cozy Furnishings (Both Floors!)
	_p(hall, "Chandelier.gltf", Vector3(1.0, 2.65, 0.0), 0.0)
	_p(hall, "Chandelier.gltf", Vector3(0.5, 5.65, 0.0), 0.0)
	_add_interior_light(hall, Vector3(1.0, 2.35, 0.0), 2.1, 10.5)
	_add_interior_light(hall, Vector3(0.5, 5.35, 0.0), 1.9, 10.0)

	# Ground Floor Tavern Feast Hall
	_p(hall, "Table_Large.gltf", Vector3(2.2, 0.04, 1.0), 0.0)
	_p(hall, "Table_Large.gltf", Vector3(2.2, 0.04, -1.6), 0.0)
	_p(hall, "Chair_1.gltf", Vector3(1.1, 0.04, 1.0), 90.0)
	_p(hall, "Chair_1.gltf", Vector3(3.3, 0.04, 1.0), -90.0)
	_p(hall, "Stool.gltf", Vector3(1.1, 0.04, -1.6), 0.0)
	_p(hall, "Table_Plate.gltf", Vector3(2.0, 0.82, 1.0), 0.0)
	_p(hall, "Table_Fork.gltf", Vector3(1.8, 0.82, 1.0), 0.0)
	_p(hall, "Table_Knife.gltf", Vector3(2.2, 0.82, 1.0), 0.0)
	_p(hall, "Table_Spoon.gltf", Vector3(2.3, 0.82, 0.9), 0.0)
	_p(hall, "Mug.gltf", Vector3(2.4, 0.82, 1.2), 0.0)
	_p(hall, "CandleStick_Triple.gltf", Vector3(2.2, 0.82, -1.6), 0.0)
	_p(hall, "Bookcase_2.gltf", Vector3(0.2, 0.04, -3.4), 0.0)
	_p(hall, "Cabinet.gltf", Vector3(3.6, 0.04, -3.4), 0.0)
	_p(hall, "Barrel_Holder.gltf", Vector3(-1.4, 0.04, -3.2), 0.0)

	# Upstairs Loft Bedrooms
	_p(hall, "Bed_Twin1.gltf", Vector3(3.4, 3.04, -2.5), -90.0)
	_p(hall, "Bed_Twin2.gltf", Vector3(3.4, 3.04, 1.2), -90.0)
	_p(hall, "Nightstand_Shelf.gltf", Vector3(4.1, 3.04, -0.6), -90.0)
	_p(hall, "CandleStick.gltf", Vector3(4.1, 3.80, -0.6), 0.0)
	_p(hall, "BookStand.gltf", Vector3(0.5, 3.04, -2.6), 0.0)
	_p(hall, "Banner_1_Cloth.gltf", Vector3(4.8, 4.3, 0.0), -90.0)
	_p(hall, "Banner_2_Cloth.gltf", Vector3(-4.8, 4.3, 2.2), 90.0)

	# Walkable Multi-Story Colliders (Ground floor, 2nd floor w/ stairwell opening, Balcony, Ramp Stairs!)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	# Ground floor slab
	_add_box_col(body, Vector3(0.0, -0.14, 0.0), Vector3(10.2, 0.30, 8.2))
	# 2nd floor slabs (leaving x < -2.9, z in [-2.0..+2.15] open for the stairs, with solid top landing at z in [-4.1..-2.0]!)
	_add_box_col(body, Vector3(1.1, 2.94, 0.0), Vector3(8.0, 0.22, 8.2))
	_add_box_col(body, Vector3(-4.0, 2.94, -3.05), Vector3(2.2, 0.22, 2.1))
	_add_box_col(body, Vector3(-4.0, 2.94, 3.12), Vector3(2.2, 0.22, 1.95))
	# Upstairs stairwell guard rail collider so players don't accidentally step sideways off the 2nd floor
	_add_box_col(body, Vector3(-2.88, 3.55, 0.05), Vector3(0.16, 1.05, 4.1))
	# Balcony floor + railing
	_add_box_col(body, Vector3(0.0, 2.94, 5.0), Vector3(6.2, 0.22, 2.1))
	_add_box_col(body, Vector3(0.0, 3.55, 6.0), Vector3(6.2, 1.1, 0.2))
	_add_box_col(body, Vector3(-3.05, 3.55, 5.0), Vector3(0.2, 1.1, 2.1))
	_add_box_col(body, Vector3(3.05, 3.55, 5.0), Vector3(0.2, 1.1, 2.1))
	# Smooth Walkable Staircase Ramp (x = -3.8, rising from z=+2.0 y=0.0 to z=-2.0 y=3.0!)
	_add_box_col(body, Vector3(-3.8, 1.48, 0.0), Vector3(1.75, 0.22, 5.0), 36.8)
	# Perimeter Walls (2 full stories = 6.1m tall!)
	_add_box_col(body, Vector3(0.0, 3.05, -4.02), Vector3(10.2, 6.1, 0.34))
	_add_box_col(body, Vector3(-5.02, 3.05, 0.0), Vector3(0.34, 6.1, 8.2))
	_add_box_col(body, Vector3(5.02, 3.05, 0.0), Vector3(0.34, 6.1, 8.2))
	# Front Wall Left/Right of ground & 2nd floor centered doors
	_add_box_col(body, Vector3(-2.9, 3.05, 4.02), Vector3(4.35, 6.1, 0.34))
	_add_box_col(body, Vector3(2.9, 3.05, 4.02), Vector3(4.35, 6.1, 0.34))
	_add_box_col(body, Vector3(0.0, 2.72, 4.02), Vector3(1.45, 0.65, 0.34))
	_add_box_col(body, Vector3(0.0, 5.72, 4.02), Vector3(1.45, 0.65, 0.34))
	# Top Ceiling
	_add_box_col(body, Vector3(0.0, 6.15, 0.0), Vector3(10.2, 0.35, 8.2))
	hall.add_child(body)
	return hall


## Places authentic frontier architecture across Goldleaf, Willowbrook, Sunscar & Keeps
## showcasing 100% of all remaining Medieval Village modular roof, stair, overhang, fence & masonry pieces!
static func build_frontier_architecture_showcase(
	parent: Node3D,
	terrain: StylizedTerrain,
	goldleaf_pos: Vector2 = Vector2(440.0, 88.0),
	willowbrook_pos: Vector2 = Vector2(-24.0, 282.0),
	suncrest_pos: Vector2 = Vector2(562.0, -458.0)
) -> void:
	# 1. Goldleaf Stone Terrace & Watchtower Pavilion
	var gt_x: float = goldleaf_pos.x
	var gt_z: float = goldleaf_pos.y
	var gt := Node3D.new()
	gt.name = "GoldleafTerracePavilion"
	gt.position = Vector3(gt_x, terrain.get_height(gt_x, gt_z), gt_z)
	parent.add_child(gt)

	_v(gt, "Floor_UnevenBrick.gltf", Vector3(0.0, 0.03, 0.0), 0.0)
	_v(gt, "Floor_WoodDark_OverhangCorner.gltf", Vector3(-2.0, 0.03, 2.0), 0.0)
	_v(gt, "Floor_WoodDark_OverhangCorner2.gltf", Vector3(2.0, 0.03, 2.0), 0.0)
	_v(gt, "Floor_WoodLight_OverhangCorner.gltf", Vector3(-2.0, 0.03, -2.0), 0.0)
	_v(gt, "Floor_WoodLight_OverhangCorner2.gltf", Vector3(2.0, 0.03, -2.0), 0.0)
	_v(gt, "Wall_BottomCover.gltf", Vector3(0.0, 0.0, -3.0), 0.0)
	_v(gt, "Roof_Tower_RoundTiles.gltf", Vector3(0.0, 3.2, 0.0), 0.0)
	_v(gt, "Roof_FrontSupports.gltf", Vector3(0.0, 2.8, 2.5), 0.0)
	_v(gt, "Roof_Support2.gltf", Vector3(0.0, 2.8, -2.5), 180.0)
	_v(gt, "Roof_Log.gltf", Vector3(0.0, 3.0, 0.0), 0.0)
	_v(gt, "Roof_2x4_RoundTile.gltf", Vector3(4.0, 2.8, 0.0), 0.0)
	_v(gt, "Roof_Modular_RoundTiles.gltf", Vector3(-4.0, 2.8, 0.0), 0.0)
	_v(gt, "Roof_RoundTile_2x1.gltf", Vector3(4.0, 2.8, 3.0), 0.0)
	_v(gt, "Roof_RoundTile_2x1_Long.gltf", Vector3(-4.0, 2.8, 3.0), 0.0)

	# Decorative Stone/Iron Borders & Fences around terrace
	_v(gt, "Prop_ExteriorBorder_Corner.gltf", Vector3(-4.0, 0.0, 4.0), 0.0)
	_v(gt, "Prop_ExteriorBorder_Straight1.gltf", Vector3(-2.0, 0.0, 4.0), 0.0)
	_v(gt, "Prop_ExteriorBorder_Straight2.gltf", Vector3(2.0, 0.0, 4.0), 0.0)
	_v(gt, "Prop_MetalFence_Ornament.gltf", Vector3(-4.0, 0.0, -4.0), 0.0)
	_v(gt, "Prop_MetalFence_Simple.gltf", Vector3(-2.0, 0.0, -4.0), 0.0)
	_v(gt, "Prop_WoodenFence_Extension2.gltf", Vector3(2.0, 0.0, -4.0), 0.0)
	_v(gt, "Prop_Crate.gltf", Vector3(3.2, 0.0, 2.5), 25.0)
	_v(gt, "Prop_Vine5.gltf", Vector3(-3.8, 0.4, -3.8), 0.0)
	_v(gt, "Prop_Vine6.gltf", Vector3(3.8, 0.4, -3.8), 90.0)
	_v(gt, "Prop_Vine9.gltf", Vector3(0.0, 0.4, -3.8), 180.0)
	_v(gt, "Prop_Brick1.gltf", Vector3(-3.2, 0.0, 3.2), 10.0)
	_v(gt, "Prop_Brick2.gltf", Vector3(-2.6, 0.0, 3.5), 40.0)
	_v(gt, "Prop_Brick3.gltf", Vector3(2.6, 0.0, 3.4), 70.0)
	_v(gt, "Prop_Brick4.gltf", Vector3(3.3, 0.0, 3.1), 110.0)

	# 2. Willowbrook Covered Market Barn & Overhangs
	var wb_x: float = willowbrook_pos.x
	var wb_z: float = willowbrook_pos.y
	var barn := Node3D.new()
	barn.name = "WillowbrookMarketBarn"
	barn.position = Vector3(wb_x, terrain.get_height(wb_x, wb_z), wb_z)
	parent.add_child(barn)

	var overhang_parts: PackedStringArray = [
		"Overhang_Plaster_Corner.gltf", "Overhang_Plaster_Corner_Front.gltf",
		"Overhang_Plaster_Long.gltf", "Overhang_Plaster_Short.gltf",
		"Overhang_RoofIncline_Plaster.gltf", "Overhang_RoofIncline_UnevenBricks.gltf",
		"Overhang_Roof_Plaster.gltf", "Overhang_Roof_UnevenBricks.gltf",
		"Overhang_Side_Plaster_Long_L.gltf", "Overhang_Side_Plaster_Long_R.gltf",
		"Overhang_Side_Plaster_Short_L.gltf", "Overhang_Side_Plaster_Short_R.gltf",
		"Overhang_Side_UnevenBrick_Long_L.gltf", "Overhang_Side_UnevenBrick_Long_R.gltf",
		"Overhang_Side_UnevenBrick_Short_L.gltf", "Overhang_Side_UnevenBrick_Short_R.gltf",
		"Overhang_UnevenBrick_Corner.gltf", "Overhang_UnevenBrick_Corner_Front.gltf",
		"Overhang_UnevenBrick_Long.gltf", "Overhang_UnevenBrick_Short.gltf",
	]
	for idx in overhang_parts.size():
		var ox_off: float = float((idx % 5) - 2) * 2.2
		var oz_off: float = -4.0 if idx < 10 else 4.0
		_v(barn, overhang_parts[idx], Vector3(ox_off, 2.8, oz_off), 0.0 if idx < 10 else 180.0)

	var wood_roofs: PackedStringArray = [
		"Roof_Wooden_2x1.gltf", "Roof_Wooden_2x1_Center.gltf", "Roof_Wooden_2x1_Center_Mirror.gltf",
		"Roof_Wooden_2x1_Corner.gltf", "Roof_Wooden_2x1_L.gltf", "Roof_Wooden_2x1_Middle.gltf", "Roof_Wooden_2x1_R.gltf",
	]
	for wi in wood_roofs.size():
		_v(barn, wood_roofs[wi], Vector3(float(wi - 3) * 1.8, 3.1, 0.0), 0.0)

	var hole_covers: PackedStringArray = [
		"HoleCover_90Angle.gltf", "HoleCover_90Half.gltf", "HoleCover_Straight.gltf", "HoleCover_StraightHalf.gltf",
	]
	for hi in hole_covers.size():
		_v(barn, hole_covers[hi], Vector3(float(hi - 2) * 2.0, 0.03, 0.0), 0.0)

	# 3. Suncrest Keep Grand Masonry Stairs & Modular Roof Compound
	var sk_x: float = suncrest_pos.x
	var sk_z: float = suncrest_pos.y
	var keep := Node3D.new()
	keep.name = "SuncrestKeepCompound"
	keep.position = Vector3(sk_x, terrain.get_height(sk_x, sk_z), sk_z)
	parent.add_child(keep)

	var stair_parts: PackedStringArray = [
		"Stair_Interior_Simple.gltf", "Stair_Interior_Solid.gltf", "Stair_Interior_SolidExtended.gltf",
		"Stairs_Exterior_NoFirstStep.gltf", "Stairs_Exterior_Platform.gltf", "Stairs_Exterior_Platform45.gltf",
		"Stairs_Exterior_Platform45Clean.gltf", "Stairs_Exterior_PlatformU.gltf", "Stairs_Exterior_SidePlatform.gltf",
		"Stairs_Exterior_Sides.gltf", "Stairs_Exterior_Sides45.gltf", "Stairs_Exterior_SidesU.gltf",
		"Stairs_Exterior_SingleSide.gltf", "Stairs_Exterior_SingleSideThick.gltf", "Stairs_Exterior_Straight.gltf",
		"Stairs_Exterior_Straight_Center.gltf", "Stairs_Exterior_Straight_L.gltf", "Stairs_Exterior_Straight_R.gltf",
	]
	for si in stair_parts.size():
		var ang: float = float(si) * TAU / float(stair_parts.size())
		_v(keep, stair_parts[si], Vector3(cos(ang) * 14.0, 0.0, sin(ang) * 14.0), rad_to_deg(-ang))

	var roof_variants: PackedStringArray = [
		"Roof_Front_Brick2.gltf", "Roof_Front_Brick4.gltf", "Roof_Front_Brick4_Half_L.gltf", "Roof_Front_Brick4_Half_R.gltf",
		"Roof_Front_Brick6_Half_L.gltf", "Roof_Front_Brick6_Half_R.gltf", "Roof_Front_Brick8_Half_L.gltf", "Roof_Front_Brick8_Half_R.gltf",
		"Roof_RoundTiles_4x4.gltf", "Roof_RoundTiles_4x6.gltf", "Roof_RoundTiles_4x8.gltf",
		"Roof_RoundTiles_6x4.gltf", "Roof_RoundTiles_6x8.gltf", "Roof_RoundTiles_6x10.gltf", "Roof_RoundTiles_6x12.gltf", "Roof_RoundTiles_6x14.gltf",
		"Roof_RoundTiles_8x8.gltf", "Roof_RoundTiles_8x12.gltf", "Roof_RoundTiles_8x14.gltf",
	]
	# Arrange ruined manor/armory pavilion roof segments cleanly around Suncrest Keep perimeter!
	for ri in roof_variants.size():
		var row: int = ri / 5
		var col_i: int = ri % 5
		var rx_off: float = float(col_i - 2) * 8.5
		var rz_off: float = -24.0 - float(row) * 9.5
		var ry: float = terrain.get_height(sk_x + rx_off, sk_z + rz_off) - keep.position.y
		_v(keep, roof_variants[ri], Vector3(rx_off, ry + 0.05, rz_off), float(ri * 15))
