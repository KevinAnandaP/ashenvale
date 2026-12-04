extends Control
## Temporary placeholder for Milestone 2's Character Creator so Milestone 1's
## scene transition flow can be tested end-to-end.

@onready var back_btn: Button = $Center/Panel/Box/BackBtn


func _ready() -> void:
	theme = UIThemeFactory.get_theme()
	back_btn.pressed.connect(func() -> void: SceneTransition.change_scene("res://scenes/ui/main_menu.tscn", 0.5))
	UIThemeFactory.bind_button_sfx(self)
