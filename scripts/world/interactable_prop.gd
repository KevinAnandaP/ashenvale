extends Node3D
class_name InteractableProp
## Village interactable station: Blacksmith Anvil, Alchemy Cauldron, Outfit Wardrobe, or Treasure Chest.

@export_enum("forge", "potion_shop", "outfit", "chest") var station_type: String = "forge"
@export var chest_gold: int = 45

var _opened: bool = false


func _ready() -> void:
	var area := Area3D.new()
	area.name = "InteractTrigger"
	area.collision_layer = 16
	area.collision_mask = 0
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.0
	col.shape = sphere
	area.add_child(col)
	add_child(area)


func get_prompt() -> String:
	match station_type:
		"forge":
			var next_w := GameState.get_next_locked_weapon()
			if next_w.is_empty():
				return "[E] Blacksmith Anvil (All Weapons Forged)"
			return "[E] Forge %s (%d Gold)" % [next_w["name"], next_w["cost"]]
		"potion_shop":
			return "[E] Brew Health Potion (15 Gold)"
		"outfit":
			var target := "Peasant" if GameState.is_ranger_outfit else "Ranger"
			return "[E] Switch to %s Outfit" % target
		"chest":
			return "" if _opened else "[E] Open Treasure Chest"
	return ""


func interact(player: Node3D) -> void:
	match station_type:
		"forge":
			GameState.unlock_next_weapon()
		"potion_shop":
			if GameState.gold >= 15:
				GameState.add_gold(-15)
				GameState.add_potion(1)
				AudioManager.play_ui("select")
				GameState.notify("Brewed a Health Potion! (-15 Gold)")
			else:
				AudioManager.play_ui("error")
				GameState.notify("Need 15 Gold to brew a potion.")
		"outfit":
			if player.has_method("swap_outfit"):
				player.swap_outfit(not GameState.is_ranger_outfit)
				AudioManager.play_ui("swipe")
				GameState.notify("Switched outfit!")
		"chest":
			if _opened:
				return
			_opened = true
			GameState.add_gold(chest_gold)
			GameState.add_potion(1)
			AudioManager.play_ui("popup_open")
			VfxBillboard.spawn_vfx_free(get_tree().current_scene, global_position + Vector3(0, 1.0, 0), "Effect_PuffAndStars_1_120x109.png", 120, 109, 1.4, Color(1.0, 0.9, 0.3))
			DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 1.6, 0), "+%d Gold & Potion!" % chest_gold, Color(1.0, 0.85, 0.2), true)
			GameState.notify("Found %d Gold and a Health Potion!" % chest_gold)
			GameState.set_interact_prompt("")
