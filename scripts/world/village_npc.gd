class_name VillageNPC
extends Node3D
## Living Outpost NPC powered by ModularCharacterRig + UAL1/UAL2 animations.
## Gives Ashenvale Outpost real life using your Peasant/Ranger outfits, hairstyles, and tools.

const RIG_SCENE := preload("res://scenes/character/modular_character_rig.tscn")
const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

var npc_name: String = "Villager"
var npc_role: String = "Outpost Resident"
var profile: Dictionary = {}
var weapon_id: String = ""
var offhand_id: String = ""
var sheathed_on_back: bool = true
var hold_torch: bool = false
var idle_state: String = "NPC_FoldArms"

var _rig: ModularCharacterRig = null


func _ready() -> void:
	_rig = RIG_SCENE.instantiate() as ModularCharacterRig
	add_child(_rig)
	_rig.apply_profile(profile, weapon_id, offhand_id)
	if sheathed_on_back:
		_rig.set_weapons_sheathed(true)
	if hold_torch:
		_rig.toggle_torch()
	_rig.travel(idle_state, 0.0)

	# Crisp Alagard floating name plate above the NPC
	var lbl := Label3D.new()
	lbl.text = "%s\n<%s>" % [npc_name, npc_role]
	lbl.position = Vector3(0.0, 2.18, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.98, 0.91, 0.68, 0.95)
	lbl.outline_modulate = Color(0.06, 0.05, 0.07, 1.0)
	lbl.outline_size = 8
	lbl.font_size = 24
	lbl.pixel_size = 0.0065
	if ResourceLoader.exists(ALAGARD_PATH):
		lbl.font = load(ALAGARD_PATH) as Font
	add_child(lbl)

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
