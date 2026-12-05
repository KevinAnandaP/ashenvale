class_name LootChest
extends StaticBody3D
## Interactive Open-World Collectible Weapon & Treasure Chest.
## Unlocks curated KayKit weapons, shields/offhands, Gold, and Health Potions into GameManager
## so 100% of the weapon catalog is discoverable across Ashenvale with zero wasted assets!

const CHEST_MODEL_PATH := "res://assets/models/props/Chest_Wood.gltf"

@export var chest_id: String = "chest_default"
@export var chest_title: String = "Treasure Chest"
@export var weapon_rewards: PackedStringArray = []
@export var offhand_rewards: PackedStringArray = []
@export var gold_reward: int = 35
@export var potion_reward: int = 1

var _opened: bool = false
var _mesh_root: Node3D = null
var _beacon_orb: MeshInstance3D = null
var _beacon_light: OmniLight3D = null
var _player_ref: Node3D = null
var _vis_timer: float = 0.0
var _beacon_active: bool = true


func _ready() -> void:
	add_to_group("interactables")
	collision_layer = 1
	collision_mask = 0

	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("is_chest_opened"):
		_opened = bool(gm.call("is_chest_opened", chest_id))

	_mesh_root = Node3D.new()
	_mesh_root.name = "ChestVisual"
	add_child(_mesh_root)

	if ResourceLoader.exists(CHEST_MODEL_PATH):
		var pk: PackedScene = load(CHEST_MODEL_PATH) as PackedScene
		if pk != null:
			var inst: Node3D = pk.instantiate() as Node3D
			inst.scale = Vector3(1.3, 1.3, 1.3)
			_mesh_root.add_child(inst)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.25, 0.95, 0.95)
	col.shape = box
	col.position = Vector3(0.0, 0.48, 0.0)
	add_child(col)

	if not _opened:
		_build_loot_beacon()
		_vis_timer = randf_range(0.05, 0.55)
	else:
		_apply_opened_visual()
		set_process(false)


func _build_loot_beacon() -> void:
	_beacon_orb = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.12
	sp.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.25)
	mat.emission_energy_multiplier = 3.2
	sp.material = mat
	_beacon_orb.mesh = sp
	_beacon_orb.position = Vector3(0.0, 1.25, 0.0)
	add_child(_beacon_orb)

	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(0.0, 1.25, 0.0)
	_beacon_light.light_color = Color(1.0, 0.84, 0.32)
	_beacon_light.light_energy = 1.6
	_beacon_light.omni_range = 7.0
	_beacon_light.distance_fade_enabled = true
	_beacon_light.distance_fade_begin = 40.0
	_beacon_light.distance_fade_length = 12.0
	add_child(_beacon_light)


func _process(delta: float) -> void:
	if _opened or _beacon_orb == null or not is_instance_valid(_beacon_orb):
		set_process(false)
		return
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = 0.55
		if not is_instance_valid(_player_ref):
			var tree: SceneTree = get_tree()
			if tree != null:
				var p: Node = tree.get_first_node_in_group("player")
				if p is Node3D:
					_player_ref = p as Node3D
		if is_instance_valid(_player_ref):
			_beacon_active = global_position.distance_squared_to(_player_ref.global_position) < 2704.0 # 52m
			_beacon_orb.visible = _beacon_active
			if _beacon_light != null and is_instance_valid(_beacon_light):
				_beacon_light.visible = _beacon_active
	if _beacon_active:
		var t: float = float(Time.get_ticks_msec()) * 0.003
		_beacon_orb.position.y = 1.22 + sin(t) * 0.14


func can_interact() -> bool:
	return not _opened


func get_interact_prompt() -> String:
	if _opened:
		return ""
	return "[E] Open %s" % chest_title


func interact(_actor: Node) -> void:
	if _opened:
		return
	_opened = true

	var gm: Node = get_node_or_null("/root/GameManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	var sm: Node = get_node_or_null("/root/SaveManager")

	var unlocked_names: Array[String] = []
	var first_new_weapon: String = ""
	if gm != null:
		gm.call("mark_chest_opened", chest_id)
		var wcat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary
		var scat: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
		for wid in weapon_rewards:
			var added: bool = bool(gm.call("unlock_weapon", wid, false))
			if added and wcat.has(wid):
				var wname: String = str((wcat[wid] as Dictionary).get("name", wid))
				unlocked_names.append(wname)
				if first_new_weapon.is_empty():
					first_new_weapon = wid
		for oid in offhand_rewards:
			var added_o: bool = bool(gm.call("unlock_offhand", oid, false))
			if added_o and scat.has(oid):
				unlocked_names.append(str((scat[oid] as Dictionary).get("name", oid)))
		if gold_reward > 0:
			gm.call("add_gold", gold_reward)
		if potion_reward > 0:
			gm.call("add_potion", potion_reward)

		var summary: String = ""
		if not unlocked_names.is_empty():
			var preview_list: PackedStringArray = PackedStringArray()
			for i in mini(3, unlocked_names.size()):
				preview_list.append(unlocked_names[i])
			var extra: String = " (+%d more)" % (unlocked_names.size() - 3) if unlocked_names.size() > 3 else ""
			summary = "Found: %s%s! [Tab: Swap]" % [", ".join(preview_list), extra]
		else:
			summary = "Found +%d Gold & +%d Potion!" % [gold_reward, potion_reward]
		gm.call("notify", summary)
		if sm != null and sm.has_method("save_game"):
			sm.call("save_game")

	if am != null:
		am.call("play_sfx", "chest_open", -2.5)
		am.call("play_sfx", "coin", -5.0)

	BillboardVFX.spawn(get_parent(), "loot_burst", global_position + Vector3(0.0, 1.0, 0.0), 1.35)
	var popup_txt: String = "+%d Gear!" % unlocked_names.size() if not unlocked_names.is_empty() else "+%d Gold" % gold_reward
	DamageNumber.spawn(get_parent(), global_position + Vector3(0.0, 1.75, 0.0), popup_txt, "crit")

	# Joyful open bounce tween!
	if _mesh_root != null:
		var tw: Tween = create_tween()
		tw.tween_property(_mesh_root, "scale", Vector3(1.18, 0.86, 1.18), 0.10)
		tw.tween_property(_mesh_root, "scale", Vector3(0.95, 1.12, 0.95), 0.12)
		tw.tween_property(_mesh_root, "scale", Vector3.ONE, 0.12)
	_apply_opened_visual()


func _apply_opened_visual() -> void:
	if _beacon_orb != null and is_instance_valid(_beacon_orb):
		_beacon_orb.queue_free()
		_beacon_orb = null
	if _beacon_light != null and is_instance_valid(_beacon_light):
		_beacon_light.queue_free()
		_beacon_light = null
