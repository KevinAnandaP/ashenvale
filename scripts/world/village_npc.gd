class_name VillageNPC
extends Node3D
## Living Outpost NPC powered by ModularCharacterRig + UAL1/UAL2 animations.
## Gives Ashenvale Outpost real life using your Peasant/Ranger outfits, hairstyles, and tools.

const RIG_SCENE := preload("res://scenes/character/modular_character_rig.tscn")
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

var npc_name: String = "Villager"
var npc_role: String = "Outpost Resident"
var interact_action: String = "" # "" | "forge" | "alchemy" | "bounty" | "scout"
var interact_prompt_text: String = ""
var profile: Dictionary = {}
var weapon_id: String = ""
var offhand_id: String = ""
var sheathed_on_back: bool = true
var hold_torch: bool = false
var idle_state: String = "NPC_FoldArms"

var _rig: ModularCharacterRig = null
var _name_lbl: Label3D = null
var _player_ref: Node3D = null
var _sleep_timer: float = 0.0
var _is_sleeping: bool = false

const SLEEP_DIST_SQ := 5625.0 # 75m
const LABEL_DIST_SQ := 900.0  # 30m


func _ready() -> void:
	if not interact_action.is_empty():
		add_to_group("interactables")
	_rig = RIG_SCENE.instantiate() as ModularCharacterRig
	add_child(_rig)
	_rig.apply_profile(profile, weapon_id, offhand_id)
	if sheathed_on_back:
		_rig.set_weapons_sheathed(true)
	if hold_torch:
		_rig.toggle_torch()
	_rig.travel(idle_state, 0.0)

	# Crisp Alagard floating name plate above the NPC
	_name_lbl = Label3D.new()
	_name_lbl.text = "%s\n<%s>" % [npc_name, npc_role]
	_name_lbl.position = Vector3(0.0, 2.18, 0.0)
	_name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_lbl.modulate = Color(0.98, 0.91, 0.68, 0.95)
	_name_lbl.outline_modulate = Color(0.06, 0.05, 0.07, 1.0)
	_name_lbl.outline_size = 8
	_name_lbl.font_size = 24
	_name_lbl.pixel_size = 0.0065
	if ResourceLoader.exists(ALAGARD_PATH):
		_name_lbl.font = load(ALAGARD_PATH) as Font
	add_child(_name_lbl)

	if interact_action == "bounty":
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null and gm.has_signal("quests_changed"):
			gm.connect("quests_changed", _refresh_bounty_indicator)
		_refresh_bounty_indicator()

	_sleep_timer = randf_range(0.05, 0.55)
	# Light body collider so the player doesn't walk straight through the NPC
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	body.add_child(col)
	add_child(body)


func _process(delta: float) -> void:
	_sleep_timer -= delta
	if _sleep_timer > 0.0:
		return
	_sleep_timer = 0.55
	if not is_instance_valid(_player_ref):
		var tree: SceneTree = get_tree()
		if tree != null:
			var p: Node = tree.get_first_node_in_group("player")
			if p is Node3D:
				_player_ref = p as Node3D
	if not is_instance_valid(_player_ref):
		return
	var d_sq: float = global_position.distance_squared_to(_player_ref.global_position)
	var want_sleep: bool = d_sq > SLEEP_DIST_SQ
	if want_sleep != _is_sleeping:
		_is_sleeping = want_sleep
		if _rig != null:
			_rig.visible = not _is_sleeping
			_rig.set_animation_paused(_is_sleeping)
	if _name_lbl != null:
		_name_lbl.visible = (not _is_sleeping) and (d_sq <= LABEL_DIST_SQ)


func _refresh_bounty_indicator() -> void:
	if _name_lbl == null or interact_action != "bounty":
		return
	var gm: Node = get_node_or_null("/root/GameManager")
	var has_ready: bool = gm != null and gm.has_method("has_any_quest_ready_to_claim") and bool(gm.call("has_any_quest_ready_to_claim"))
	if has_ready:
		_name_lbl.text = "[!] BOUNTY READY [!]\n%s\n<%s>" % [npc_name, npc_role]
		_name_lbl.modulate = Color(0.54, 1.0, 0.58, 1.0)
		_name_lbl.position = Vector3(0.0, 2.38, 0.0)
	else:
		_name_lbl.text = "%s\n<%s>" % [npc_name, npc_role]
		_name_lbl.modulate = Color(0.98, 0.91, 0.68, 0.95)
		_name_lbl.position = Vector3(0.0, 2.18, 0.0)


func can_interact() -> bool:
	return not interact_action.is_empty()


func get_interact_prompt() -> String:
	if not interact_prompt_text.is_empty():
		return interact_prompt_text
	return "Talk to %s (%s)" % [npc_name, npc_role]


func interact(_player_node: Node) -> void:
	if interact_action.is_empty():
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_ui", "select", -6.0)
	var hud: Node = get_tree().get_first_node_in_group("exploration_hud")
	if interact_action == "forge" or interact_action == "alchemy" or interact_action == "bounty":
		if hud != null and hud.has_method("open_rpg_modal"):
			hud.call("open_rpg_modal", interact_action)
	elif interact_action == "scout":
		var gm: Node = get_node_or_null("/root/GameManager")
		if gm != null:
			gm.call("notify", "Elara: 'Follow the crossroads North to Ruins & Twisted Grove, West to Badlands, or check Rowan's Bounties!'")
