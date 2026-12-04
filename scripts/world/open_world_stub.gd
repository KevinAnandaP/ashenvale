extends Control
## Temporary Milestone 3 entry screen verifying that the created hero profile
## was saved cleanly by SaveManager and ready to spawn into the Open World.

@onready var summary_label: Label = $Center/Panel/Box/Summary
@onready var menu_btn: Button = $Center/Panel/Box/MenuBtn


func _ready() -> void:
	theme = UIThemeFactory.get_theme()
	var p: Dictionary = GameManager.hero_profile
	var cls_id: String = str(p.get("hero_class", "vanguard"))
	var cls_name: String = str((GameManager.CLASS_CATALOG[cls_id] as Dictionary)["name"])
	var w_name: String = str(GameManager.get_equipped_weapon()["name"])
	summary_label.text = "Hero '%s' (%s %s) Saved!\nOutfit: %s (Palette %d)  |  Weapon: %s\n\nNext up in Milestone 3:\n480m x 480m Stylized Nature Open World + Third-Person Controller!" % [
		str(p.get("name", "Wanderer")),
		str(p.get("body_type", "male")).capitalize(),
		cls_name,
		str(p.get("outfit", "ranger")).capitalize(),
		int(p.get("outfit_variant", 1)),
		w_name,
	]
	menu_btn.pressed.connect(func() -> void: SceneTransition.change_scene("res://scenes/ui/main_menu.tscn", 0.5))
	UIThemeFactory.bind_button_sfx(self)
