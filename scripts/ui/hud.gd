extends CanvasLayer
## ARPG HUD showing HP, Stamina, Mana, XP, Level, Gold, Potions, Equipped Weapon,
## Interaction Prompt, Notifications, and Controls.

@onready var hp_bar: ProgressBar = $Margin/TopLeft/StatsBox/HpBar
@onready var hp_label: Label = $Margin/TopLeft/StatsBox/HpBar/HpText
@onready var stamina_bar: ProgressBar = $Margin/TopLeft/StatsBox/StaminaBar
@onready var mana_bar: ProgressBar = $Margin/TopLeft/StatsBox/ManaBar
@onready var xp_bar: ProgressBar = $Margin/TopLeft/StatsBox/XpBar
@onready var level_label: Label = $Margin/TopLeft/StatsBox/HeaderRow/LevelLabel
@onready var gold_label: Label = $Margin/TopLeft/StatsBox/HeaderRow/GoldLabel

@onready var weapon_label: Label = $Margin/BottomLeft/LoadoutBox/WeaponLabel
@onready var potion_label: Label = $Margin/BottomLeft/LoadoutBox/PotionLabel
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/PromptLabel
@onready var toast_label: Label = $ToastLabel
@onready var fade_rect: ColorRect = $FadeRect

var _toast_timer: float = 0.0


func _ready() -> void:
	GameState.stats_changed.connect(_refresh_stats)
	GameState.gold_changed.connect(func(_g): _refresh_stats())
	GameState.potion_changed.connect(func(_p): _refresh_loadout())
	GameState.weapon_changed.connect(func(_w): _refresh_loadout())
	GameState.notification_requested.connect(_show_toast)
	GameState.interact_prompt_changed.connect(_on_prompt_changed)

	prompt_panel.visible = false
	toast_label.visible = false
	_refresh_stats()
	_refresh_loadout()

	# Smooth intro fade-in
	fade_rect.color = Color(0.05, 0.05, 0.08, 1.0)
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 0.9)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false


func _refresh_stats() -> void:
	hp_bar.max_value = GameState.max_hp
	hp_bar.value = GameState.hp
	hp_label.text = "HP %d / %d" % [int(ceil(GameState.hp)), int(GameState.max_hp)]

	stamina_bar.max_value = GameState.max_stamina
	stamina_bar.value = GameState.stamina

	mana_bar.max_value = GameState.max_mana
	mana_bar.value = GameState.mana

	xp_bar.max_value = GameState.xp_to_next
	xp_bar.value = GameState.xp

	level_label.text = "LVL %d" % GameState.level
	gold_label.text = "Gold: %d" % GameState.gold


func _refresh_loadout() -> void:
	var w := GameState.get_equipped_weapon()
	weapon_label.text = "[Tab] Weapon: %s (ATK %d)" % [w["name"], GameState.get_attack_damage(1.0)]
	potion_label.text = "[F] Health Potions: %d   |   [R] Arcane Nova (24 MP)" % GameState.potions


func _on_prompt_changed(prompt: String) -> void:
	prompt_panel.visible = not prompt.is_empty()
	prompt_label.text = prompt


func _show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	_toast_timer = 3.0
