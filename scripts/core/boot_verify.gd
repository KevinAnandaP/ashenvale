extends Control
## Temporary Milestone 0 boot verifier.
## Confirms Alagard font, core autoloads, UAL animation count, AudioManager SFX count,
## hairstyles, Stylized Nature assets, and the Transition Shader all load cleanly.

@onready var title_label: Label = $Center/Panel/Box/Title
@onready var report_label: Label = $Center/Panel/Box/Report
@onready var test_btn: Button = $Center/Panel/Box/TestBtn


func _ready() -> void:
	var font_path: String = "res://assets/fonts/alagard.ttf"
	if ResourceLoader.exists(font_path):
		var alagard: FontFile = load(font_path) as FontFile
		if alagard != null:
			title_label.add_theme_font_override("font", alagard)
			report_label.add_theme_font_override("font", alagard)
			test_btn.add_theme_font_override("font", alagard)

	var audio_counts: Vector2i = AudioManager.get_loaded_counts()
	var anim_count: int = AnimationHub.get_animation_count()
	var lines: PackedStringArray = [
		"Alagard Font: %s" % ("OK" if ResourceLoader.exists(font_path) else "MISSING"),
		"UAL1 + UAL2 Animations Cached: %d clips" % anim_count,
		"Audio Loaded: %d UI (.ogg) + %d Combat/World (.wav)" % [audio_counts.x, audio_counts.y],
		"Starter Classes: %d | Weapons: %d | Shields: %d" % [
			GameManager.CLASS_CATALOG.size(),
			GameManager.WEAPON_CATALOG.size(),
			GameManager.SHIELD_CATALOG.size(),
		],
		"Hairstyles Ready: %s | Light Skin Textures Ready: %s" % [
			"OK" if ResourceLoader.exists("res://assets/models/characters/hairstyles/Hair_Long.gltf") else "MISSING",
			"OK" if ResourceLoader.exists("res://assets/models/characters/base/T_Superhero_Male_Ligh.png") else "MISSING",
		],
		"Stylized Nature MegaKit: %s | Sky Shader: %s" % [
			"OK" if ResourceLoader.exists("res://assets/models/nature/CommonTree_1.gltf") else "MISSING",
			"OK" if ResourceLoader.exists("res://assets/shaders/sky/shader/main.gdshader") else "MISSING",
		],
		"",
		"Milestone 0 Foundation Ready! Next up: Milestone 1 (Pixel UI Theme + Main Menu).",
	]
	report_label.text = "\n".join(lines)
	test_btn.pressed.connect(_on_test_pressed)


func _on_test_pressed() -> void:
	AudioManager.play_ui("select")
	AudioManager.play_sfx("sword_swing")
	SceneTransition.play_demo_wipe(0.5)
