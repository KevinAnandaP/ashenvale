extends Node
## Global ARPG state: player stats, inventory, weapons, XP/leveling, and signals.

signal stats_changed
signal gold_changed(new_gold: int)
signal potion_changed(new_count: int)
signal weapon_changed(weapon_data: Dictionary)
signal level_up(new_level: int)
signal notification_requested(text: String)
signal interact_prompt_changed(prompt: String)
signal player_died

const WEAPON_CATALOG: Array[Dictionary] = [
	{
		"id": "sword_a",
		"name": "Iron Shortsword",
		"model": "res://assets/models/weapons/sword_A.gltf",
		"damage": 18,
		"range": 2.3,
		"cost": 0,
		"scale": Vector3(1.1, 1.1, 1.1),
	},
	{
		"id": "axe_a",
		"name": "Woodcutter's Axe",
		"model": "res://assets/models/weapons/axe_A.gltf",
		"damage": 26,
		"range": 2.5,
		"cost": 40,
		"scale": Vector3(1.1, 1.1, 1.1),
	},
	{
		"id": "sword_c",
		"name": "Ranger's Longsword",
		"model": "res://assets/models/weapons/sword_C.gltf",
		"damage": 34,
		"range": 2.7,
		"cost": 80,
		"scale": Vector3(1.15, 1.15, 1.15),
	},
	{
		"id": "hammer_b",
		"name": "Crag Warhammer",
		"model": "res://assets/models/weapons/hammer_B.gltf",
		"damage": 44,
		"range": 2.6,
		"cost": 140,
		"scale": Vector3(1.15, 1.15, 1.15),
	},
	{
		"id": "sword_e",
		"name": "Runeblade",
		"model": "res://assets/models/weapons/sword_E.gltf",
		"damage": 56,
		"range": 2.9,
		"cost": 220,
		"scale": Vector3(1.2, 1.2, 1.2),
	},
]

var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var max_mana: float = 60.0
var mana: float = 60.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100
var gold: int = 25
var potions: int = 3
var enemies_defeated: int = 0

var unlocked_weapons: Array[String] = ["sword_a"]
var equipped_weapon_index: int = 0
var is_ranger_outfit: bool = false


func get_equipped_weapon() -> Dictionary:
	var id := unlocked_weapons[equipped_weapon_index % unlocked_weapons.size()]
	for w in WEAPON_CATALOG:
		if w["id"] == id:
			return w
	return WEAPON_CATALOG[0]


func get_attack_damage(multiplier: float = 1.0) -> int:
	var base: float = float(get_equipped_weapon()["damage"]) + float((level - 1) * 5)
	return int(round(base * multiplier))


func cycle_weapon() -> void:
	if unlocked_weapons.size() <= 1:
		notify("Visit the Blacksmith Anvil to forge new weapons!")
		return
	equipped_weapon_index = (equipped_weapon_index + 1) % unlocked_weapons.size()
	var w := get_equipped_weapon()
	AudioManager.play_ui("swipe")
	weapon_changed.emit(w)
	notify("Equipped: %s (ATK %d)" % [w["name"], w["damage"]])


func unlock_next_weapon() -> bool:
	for w in WEAPON_CATALOG:
		var wid: String = str(w["id"])
		if not unlocked_weapons.has(wid):
			var cost: int = int(w["cost"])
			if gold >= cost:
				gold -= cost
				unlocked_weapons.append(wid)
				equipped_weapon_index = unlocked_weapons.size() - 1
				gold_changed.emit(gold)
				weapon_changed.emit(w)
				AudioManager.play_sfx("forge")
				notify("Forged %s! (-%d Gold)" % [str(w["name"]), cost])
				return true
			else:
				AudioManager.play_ui("error")
				notify("Need %d Gold to forge %s (have %d)" % [cost, str(w["name"]), gold])
				return false
	AudioManager.play_ui("cancel")
	notify("You have forged every weapon!")
	return false


func get_next_locked_weapon() -> Dictionary:
	for w in WEAPON_CATALOG:
		if not unlocked_weapons.has(w["id"]):
			return w
	return {}


func damage_player(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	stats_changed.emit()
	if hp <= 0.0:
		player_died.emit()


func heal_player(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	stats_changed.emit()


func try_use_potion() -> bool:
	if potions <= 0:
		AudioManager.play_ui("error")
		notify("No health potions left!")
		return false
	if hp >= max_hp:
		notify("Health is already full!")
		return false
	potions -= 1
	heal_player(max_hp * 0.5)
	potion_changed.emit(potions)
	AudioManager.play_sfx("heal")
	notify("Drank Health Potion (+%d HP)" % int(max_hp * 0.5))
	return true


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func add_potion(amount: int = 1) -> void:
	potions += amount
	potion_changed.emit(potions)


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(xp_to_next * 1.45))
		max_hp += 20.0
		max_mana += 10.0
		hp = max_hp
		stamina = max_stamina
		mana = max_mana
		AudioManager.play_sfx("level_up")
		level_up.emit(level)
		notify("LEVEL UP! You are now Level %d!" % level)
	stats_changed.emit()


func spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	stats_changed.emit()
	return true


func spend_mana(amount: float) -> bool:
	if mana < amount:
		return false
	mana = maxf(0.0, mana - amount)
	stats_changed.emit()
	return true


func regen_resources(delta: float, can_regen_stamina: bool = true) -> void:
	var changed := false
	if can_regen_stamina and stamina < max_stamina:
		stamina = minf(max_stamina, stamina + 24.0 * delta)
		changed = true
	if mana < max_mana:
		mana = minf(max_mana, mana + 7.0 * delta)
		changed = true
	if changed:
		stats_changed.emit()


func respawn_player() -> void:
	hp = max_hp
	stamina = max_stamina
	mana = max_mana
	stats_changed.emit()
	notify("Revived at Ashenvale Village.")


func notify(text: String) -> void:
	notification_requested.emit(text)


func set_interact_prompt(prompt: String) -> void:
	interact_prompt_changed.emit(prompt)
