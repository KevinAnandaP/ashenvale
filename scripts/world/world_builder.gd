extends Node3D
## Builds the Ashenvale ARPG world at startup using your Quaternius Village,
## Nature, Fantasy Props, Bestiary enemies, and Day/Night Sky Shader.

const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")

@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var props_root: Node3D = $WorldGeometry
@onready var enemies_root: Node3D = $Enemies

var _sky_mat: ShaderMaterial = null
var _time_of_day: float = 0.25 # Starts in bright morning; slowly cycles


func _ready() -> void:
	_setup_sky_shader()
	_build_village_hub()
	_build_nature_and_wilds()
	_spawn_enemies()
	GameState.notify("Welcome to Ashenvale! Visit the Anvil, smack the Dummy, or venture North!")


func _process(delta: float) -> void:
	# Gentle day/sunset/night cycle (~4 minutes per full day)
	_time_of_day = fmod(_time_of_day + delta * 0.004, 1.0)
	var sun_angle := lerpf(-25.0, -155.0, (sin(_time_of_day * TAU) * 0.5 + 0.5))
	sun.rotation_degrees.x = sun_angle
	if _sky_mat != null:
		var mix_val := sin(_time_of_day * TAU)
		_sky_mat.set_shader_parameter("day_night_mix", clampf(mix_val, -0.7, 0.9))


func _setup_sky_shader() -> void:
	var shader_path := "res://assets/shaders/sky/shader/main.gdshader"
	if not ResourceLoader.exists(shader_path):
		return
	var sky_shader := load(shader_path) as Shader
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sky_shader
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_01.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_01", load("res://assets/shaders/sky/textures/clouds/clouds_01.tres"))
	if ResourceLoader.exists("res://assets/shaders/sky/textures/clouds/clouds_02.tres"):
		_sky_mat.set_shader_parameter("cloud_tex_02", load("res://assets/shaders/sky/textures/clouds/clouds_02.tres"))
	_sky_mat.set_shader_parameter("cloud_density", 0.75)
	_sky_mat.set_shader_parameter("wind_speed", Vector2(0.06, 0.03))
	_sky_mat.set_shader_parameter("day_night_mix", 0.75)

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	var env := world_env.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky


func _build_village_hub() -> void:
	# Cobblestone village square path
	for x in range(-3, 4):
		for z in range(-2, 4):
			_place_gltf("res://assets/models/village/Floor_Brick.gltf", Vector3(x * 2.0, 0.02, z * 2.0), 0.0, Vector3.ONE, false)

	# Road heading north toward the Twisted Woods
	for i in range(1, 16):
		_place_gltf("res://assets/models/nature/RockPath_Square_Wide.gltf", Vector3(randf_range(-0.4, 0.4), 0.03, -6.0 - i * 2.4), randf_range(-0.1, 0.1), Vector3(1.3, 1.0, 1.3), false)

	# Simple cozy cottage on the west side of the square
	_build_simple_cottage(Vector3(-12.0, 0.0, 2.0), 90.0)
	# Tavern / Guild Hall on the east side
	_build_simple_cottage(Vector3(12.0, 0.0, 2.0), -90.0)

	# Village wooden fences framing the hub
	for x in [-9.0, -7.0, 7.0, 9.0]:
		_place_gltf("res://assets/models/village/Prop_WoodenFence_Single.gltf", Vector3(x, 0.0, -7.5), 0.0, Vector3.ONE, true, Vector3(2.0, 1.2, 0.4))

	# Blacksmith area (West)
	var anvil := _place_gltf("res://assets/models/props/Anvil.gltf", Vector3(-6.2, 0.0, -1.5), 35.0, Vector3(1.2, 1.2, 1.2), true, Vector3(1.2, 1.0, 1.0))
	_make_interactable(anvil, "forge")
	_place_gltf("res://assets/models/props/WeaponStand.gltf", Vector3(-7.6, 0.0, -2.2), 45.0, Vector3.ONE, true)
	_place_gltf("res://assets/models/props/Whetstone.gltf", Vector3(-5.8, 0.0, -3.0), 20.0, Vector3.ONE, false)
	_place_gltf("res://assets/models/props/Barrel.gltf", Vector3(-7.4, 0.0, 0.2), 0.0, Vector3.ONE, true)
	_place_torch(Vector3(-5.5, 0.0, -0.5))

	# Alchemy & Market Stall (East)
	_place_gltf("res://assets/models/props/Stall_Empty.gltf", Vector3(6.8, 0.0, -1.5), -35.0, Vector3.ONE, true, Vector3(2.4, 2.2, 1.6))
	var cauldron := _place_gltf("res://assets/models/props/Cauldron.gltf", Vector3(5.4, 0.0, -1.8), 0.0, Vector3(1.2, 1.2, 1.2), true, Vector3(1.1, 1.0, 1.1))
	_make_interactable(cauldron, "potion_shop")
	_place_gltf("res://assets/models/props/Barrel_Apples.gltf", Vector3(6.5, 0.0, 0.6), 15.0, Vector3.ONE, true)
	_place_gltf("res://assets/models/props/FarmCrate_Carrot.gltf", Vector3(7.6, 0.0, 1.2), -20.0, Vector3.ONE, true)
	_place_torch(Vector3(5.2, 0.0, -0.2))

	# Outfit Wardrobe Chest (South-West)
	var wardrobe := _place_gltf("res://assets/models/props/Chest_Wood.gltf", Vector3(-4.5, 0.0, 5.5), 145.0, Vector3(1.25, 1.25, 1.25), true)
	_make_interactable(wardrobe, "outfit")

	# Training Dummy (South-East of square)
	var dummy := TrainingDummy.new()
	dummy.name = "TrainingDummy"
	dummy.position = Vector3(4.5, 0.0, 5.2)
	dummy.rotation_degrees.y = -140.0
	props_root.add_child(dummy)
	if ResourceLoader.exists("res://assets/models/props/Dummy.gltf"):
		var dummy_packed: PackedScene = load("res://assets/models/props/Dummy.gltf") as PackedScene
		if dummy_packed != null:
			var dummy_mesh: Node3D = dummy_packed.instantiate() as Node3D
			dummy_mesh.scale = Vector3(1.15, 1.15, 1.15)
			dummy.add_child(dummy_mesh)
	var dummy_body := StaticBody3D.new()
	var dummy_col := CollisionShape3D.new()
	var dummy_box := BoxShape3D.new()
	dummy_box.size = Vector3(0.9, 1.8, 0.9)
	dummy_col.shape = dummy_box
	dummy_col.position = Vector3(0.0, 0.9, 0.0)
	dummy_body.add_child(dummy_col)
	dummy.add_child(dummy_body)

	# Wagon & decorative crates
	_place_gltf("res://assets/models/village/Prop_Wagon.gltf", Vector3(-2.5, 0.0, 10.5), 25.0, Vector3.ONE, true, Vector3(2.5, 1.8, 4.0))
	_place_gltf("res://assets/models/props/Crate_Wooden.gltf", Vector3(1.2, 0.0, 9.5), 10.0, Vector3.ONE, true)


func _build_simple_cottage(origin: Vector3, yaw_deg: float) -> void:
	var cottage := Node3D.new()
	cottage.position = origin
	cottage.rotation_degrees.y = yaw_deg
	props_root.add_child(cottage)

	# 3x2 modular wall footprint + round tile roof
	var parts: Array = [
		["Wall_Plaster_Door_Round.gltf", Vector3(0, 0, 2), 0.0],
		["Wall_Plaster_Window_Wide_Round.gltf", Vector3(-2, 0, 2), 0.0],
		["Wall_Plaster_Window_Wide_Round.gltf", Vector3(2, 0, 2), 0.0],
		["Wall_Plaster_Straight.gltf", Vector3(0, 0, -2), 180.0],
		["Wall_Plaster_Straight.gltf", Vector3(-2, 0, -2), 180.0],
		["Wall_Plaster_Straight.gltf", Vector3(2, 0, -2), 180.0],
		["Wall_UnevenBrick_Straight.gltf", Vector3(-3, 0, 0), -90.0],
		["Wall_UnevenBrick_Straight.gltf", Vector3(3, 0, 0), 90.0],
		["Door_1_Round.gltf", Vector3(0, 0, 2), 0.0],
		["Roof_RoundTiles_6x6.gltf", Vector3(0, 3.0, 0), 0.0],
		["Prop_Chimney.gltf", Vector3(1.8, 4.2, -0.8), 0.0],
	]
	for p in parts:
		var path: String = "res://assets/models/village/" + str(p[0])
		if ResourceLoader.exists(path):
			var packed_part: PackedScene = load(path) as PackedScene
			if packed_part != null:
				var inst: Node3D = packed_part.instantiate() as Node3D
				inst.position = p[1] as Vector3
				inst.rotation_degrees.y = float(p[2])
				cottage.add_child(inst)

	# Solid box collider for the cottage footprint
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.4, 4.0, 4.4)
	col.shape = box
	col.position = Vector3(0, 2.0, 0)
	body.add_child(col)
	cottage.add_child(body)


func _build_nature_and_wilds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# Lush trees around the perimeter and east/west meadows
	var lush_trees: Array[String] = [
		"res://assets/models/nature/CommonTree_1.gltf",
		"res://assets/models/nature/CommonTree_2.gltf",
		"res://assets/models/nature/CommonTree_3.gltf",
		"res://assets/models/nature/Pine_1.gltf",
		"res://assets/models/nature/Pine_2.gltf",
	]
	for i in 38:
		var pos := Vector3(rng.randf_range(-42.0, 42.0), 0.0, rng.randf_range(-12.0, 36.0))
		if pos.length() < 15.5 or absf(pos.x) < 3.5:
			continue
		var s: float = rng.randf_range(0.95, 1.4)
		_place_gltf(lush_trees[i % lush_trees.size()], pos, rng.randf_range(0.0, 360.0), Vector3(s, s, s), true, Vector3(0.9, 3.0, 0.9))

	# Twisted & Dead Woods in the North (monster territory!)
	var dark_trees: Array[String] = [
		"res://assets/models/nature/TwistedTree_1.gltf",
		"res://assets/models/nature/TwistedTree_2.gltf",
		"res://assets/models/nature/TwistedTree_3.gltf",
		"res://assets/models/nature/DeadTree_1.gltf",
		"res://assets/models/nature/DeadTree_2.gltf",
	]
	for i in 32:
		var pos := Vector3(rng.randf_range(-40.0, 40.0), 0.0, rng.randf_range(-44.0, -14.0))
		if absf(pos.x) < 4.5 and pos.z > -32.0:
			continue
		if pos.distance_to(Vector3(0.0, 0.0, -38.0)) < 8.5:
			continue # Keep boss clearing open
		var s: float = rng.randf_range(1.0, 1.45)
		_place_gltf(dark_trees[i % dark_trees.size()], pos, rng.randf_range(0.0, 360.0), Vector3(s, s, s), true, Vector3(1.0, 3.0, 1.0))

	# Rocks, bushes, flowers, mushrooms
	var ground_deco: Array[String] = [
		"res://assets/models/nature/Bush_Common_Flowers.gltf",
		"res://assets/models/nature/Flower_3_Group.gltf",
		"res://assets/models/nature/Grass_Common_Tall.gltf",
		"res://assets/models/nature/Rock_Medium_1.gltf",
		"res://assets/models/nature/Mushroom_Common.gltf",
	]
	for i in 65:
		var pos := Vector3(rng.randf_range(-42.0, 42.0), 0.0, rng.randf_range(-42.0, 34.0))
		if pos.length() < 9.5:
			continue
		var model: String = ground_deco[i % ground_deco.size()]
		var is_rock: bool = model.contains("Rock_")
		_place_gltf(model, pos, rng.randf_range(0.0, 360.0), Vector3.ONE * rng.randf_range(0.85, 1.35), is_rock, Vector3(1.4, 1.0, 1.4))

	# Two hidden Treasure Chests in the wilds!
	var chest_east := _place_gltf("res://assets/models/props/Chest_Wood.gltf", Vector3(24.0, 0.0, -14.0), -110.0, Vector3(1.25, 1.25, 1.25), true)
	_make_interactable(chest_east, "chest", 55)

	var chest_boss := _place_gltf("res://assets/models/props/Chest_Wood.gltf", Vector3(0.0, 0.0, -43.5), 0.0, Vector3(1.4, 1.4, 1.4), true)
	_make_interactable(chest_boss, "chest", 120)


func _spawn_enemies() -> void:
	# Puglin scouts in the outskirts
	_spawn_enemy(EnemyController.EnemyKind.PUGLIN, "Puglin Scout", Vector3(-16.0, 0.1, -16.0), 1, false, 65, 3.7, 10, 35, 20)
	_spawn_enemy(EnemyController.EnemyKind.PUGLIN, "Puglin Raider", Vector3(18.0, 0.1, -15.0), 2, false, 80, 3.9, 12, 40, 25)
	_spawn_enemy(EnemyController.EnemyKind.PUGLIN, "Puglin Bruiser", Vector3(22.0, 0.1, -11.0), 3, false, 95, 3.5, 14, 48, 30)

	# Fast Imps in the Twisted Woods
	_spawn_enemy(EnemyController.EnemyKind.IMP, "Forest Imp", Vector3(-10.0, 0.1, -24.0), 1, false, 55, 4.9, 11, 38, 22)
	_spawn_enemy(EnemyController.EnemyKind.IMP, "Cinder Imp", Vector3(10.0, 0.1, -26.0), 2, false, 60, 5.1, 13, 42, 26)
	_spawn_enemy(EnemyController.EnemyKind.IMP, "Shadow Imp", Vector3(-6.0, 0.1, -33.0), 3, false, 70, 5.2, 14, 50, 30)

	# North Clearing Boss: Chief Puglin
	_spawn_enemy(EnemyController.EnemyKind.PUGLIN, "Chief Puglin", Vector3(0.0, 0.1, -38.0), 3, true, 260, 4.1, 22, 160, 95)


func _spawn_enemy(
	kind: EnemyController.EnemyKind,
	title: String,
	pos: Vector3,
	variant: int,
	boss: bool,
	hp: int,
	spd: float,
	dmg: int,
	xp: int,
	gold: int
) -> void:
	var e := ENEMY_SCENE.instantiate() as EnemyController
	e.enemy_kind = kind
	e.display_name = title
	e.color_variant = variant
	e.is_boss = boss
	e.max_hp = hp
	e.move_speed = spd
	e.attack_damage = dmg
	e.xp_reward = xp
	e.gold_reward = gold
	e.position = pos
	enemies_root.add_child(e)


func _place_torch(pos: Vector3) -> void:
	_place_gltf("res://assets/models/props/Torch_Metal.gltf", pos, 0.0, Vector3.ONE, false)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0.0, 1.8, 0.0)
	light.light_color = Color(1.0, 0.68, 0.32)
	light.light_energy = 1.6
	light.omni_range = 8.5
	props_root.add_child(light)


func _place_gltf(
	path: String,
	pos: Vector3,
	yaw_deg: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE,
	add_collider: bool = false,
	collider_size: Vector3 = Vector3(1.1, 1.4, 1.1)
) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scale_vec
	props_root.add_child(inst)

	if add_collider:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collider_size
		col.shape = box
		col.position = Vector3(0, collider_size.y * 0.5, 0)
		body.add_child(col)
		inst.add_child(body)

	return inst


func _make_interactable(node: Node3D, station_type: String, chest_gold: int = 45) -> void:
	if node == null:
		return
	var holder := InteractableProp.new()
	holder.station_type = station_type
	holder.chest_gold = chest_gold
	node.add_child(holder)
