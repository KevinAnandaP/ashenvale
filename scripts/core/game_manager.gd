extends Node
## Global ARPG state manager: hero appearance profile, starter classes,
## multi-archetype KayKit weapon catalog, stats, inventory, and event signals.

signal hero_profile_changed
signal stats_changed
signal gold_changed(new_gold: int)
signal potion_changed(new_count: int)
signal weapon_changed(weapon_data: Dictionary)
signal level_up(new_level: int)
signal notification_requested(text: String)
signal interact_prompt_changed(prompt: String)
signal player_died

## Starter classes selectable in Character Creation (Milestone 2).
const CLASS_CATALOG: Dictionary = {
	"vanguard": {
		"name": "Vanguard",
		"description": "Balanced blade-and-shield defender with high vitality.",
		"starter_weapon": "sword_a",
		"starter_offhand": "shield_a",
		"starter_outfit": "ranger",
		"base_hp": 120.0,
		"base_stamina": 100.0,
		"base_mana": 50.0,
	},
	"ranger": {
		"name": "Ranger",
		"description": "Agile woodland hunter armed with longbow and swift rolls.",
		"starter_weapon": "bow_a",
		"starter_offhand": "",
		"starter_outfit": "ranger",
		"base_hp": 95.0,
		"base_stamina": 120.0,
		"base_mana": 65.0,
	},
	"arcanist": {
		"name": "Arcanist",
		"description": "Wielder of elemental fire and lightning from ancient woods.",
		"starter_weapon": "staff_a",
		"starter_offhand": "grimoire_a",
		"starter_outfit": "peasant",
		"base_hp": 85.0,
		"base_stamina": 90.0,
		"base_mana": 110.0,
	},
	"warden": {
		"name": "Warden",
		"description": "Heavy-hitting woodsman crushing foes with axe and hammer.",
		"starter_weapon": "axe_a",
		"starter_offhand": "",
		"starter_outfit": "peasant",
		"base_hp": 115.0,
		"base_stamina": 110.0,
		"base_mana": 45.0,
	},
}

## Full multi-archetype KayKit Fantasy Weapons catalog.
const WEAPON_CATALOG: Dictionary = {
	"sword_a": {
		"id": "sword_a", "name": "Iron Shortsword", "archetype": "melee",
		"model": "res://assets/models/weapons/sword_A.gltf", "damage": 18, "range": 2.3, "cost": 0,
	},
	"sword_c": {
		"id": "sword_c", "name": "Ranger Longsword", "archetype": "melee",
		"model": "res://assets/models/weapons/sword_C.gltf", "damage": 30, "range": 2.6, "cost": 75,
	},
	"sword_e": {
		"id": "sword_e", "name": "Ashen Runeblade", "archetype": "melee",
		"model": "res://assets/models/weapons/sword_E.gltf", "damage": 48, "range": 2.8, "cost": 180,
	},
	"dagger_a": {
		"id": "dagger_a", "name": "Hunter's Dagger", "archetype": "melee",
		"model": "res://assets/models/weapons/dagger_A.gltf", "damage": 16, "range": 2.0, "cost": 35,
	},
	"axe_a": {
		"id": "axe_a", "name": "Woodcutter's Axe", "archetype": "heavy",
		"model": "res://assets/models/weapons/axe_A.gltf", "damage": 24, "range": 2.5, "cost": 0,
	},
	"hammer_b": {
		"id": "hammer_b", "name": "Crag Warhammer", "archetype": "heavy",
		"model": "res://assets/models/weapons/hammer_B.gltf", "damage": 42, "range": 2.7, "cost": 135,
	},
	"halberd": {
		"id": "halberd", "name": "Outpost Halberd", "archetype": "heavy",
		"model": "res://assets/models/weapons/halberd.gltf", "damage": 54, "range": 3.2, "cost": 220,
	},
	"bow_a": {
		"id": "bow_a", "name": "Ashwood Bow", "archetype": "ranged",
		"model": "res://assets/models/weapons/bow_A_withString.gltf", "damage": 20, "range": 18.0, "cost": 0,
	},
	"bow_b": {
		"id": "bow_b", "name": "Grove Recurve Bow", "archetype": "ranged",
		"model": "res://assets/models/weapons/bow_B_withString.gltf", "damage": 36, "range": 22.0, "cost": 110,
	},
	"staff_a": {
		"id": "staff_a", "name": "Elderwood Staff", "archetype": "magic",
		"model": "res://assets/models/weapons/staff_A.gltf", "damage": 22, "range": 14.0, "cost": 0,
	},
	"staff_b": {
		"id": "staff_b", "name": "Starlight Staff", "archetype": "magic",
		"model": "res://assets/models/weapons/staff_B.gltf", "damage": 40, "range": 16.0, "cost": 145,
	},
	"wand_a": {
		"id": "wand_a", "name": "Ember Wand", "archetype": "magic",
		"model": "res://assets/models/weapons/wand_A.gltf", "damage": 28, "range": 13.0, "cost": 65,
	},
}

const SHIELD_CATALOG: Dictionary = {
	"shield_a": {"id": "shield_a", "name": "Oak Buckler", "kind": "shield", "model": "res://assets/models/weapons/shield_A.gltf", "defense": 6, "cost": 0},
	"shield_b": {"id": "shield_b", "name": "Iron Kite Shield", "kind": "shield", "model": "res://assets/models/weapons/shield_B.gltf", "defense": 12, "cost": 70},
	"shield_c": {"id": "shield_c", "name": "Warden Heater Shield", "kind": "shield", "model": "res://assets/models/weapons/shield_C.gltf", "defense": 18, "cost": 140},
	"shield_wood": {"id": "shield_wood", "name": "Outpost Round Shield", "kind": "shield", "model": "res://assets/models/props/Shield_Wooden.gltf", "defense": 9, "cost": 45},
	"grimoire_a": {"id": "grimoire_a", "name": "Wildwood Grimoire", "kind": "book", "model": "res://assets/models/props/Book_5.gltf", "defense": 2, "cost": 0},
	"dagger_off": {"id": "dagger_off", "name": "Off-Hand Dirk", "kind": "weapon", "model": "res://assets/models/weapons/dagger_B.gltf", "defense": 4, "cost": 60},
}

## Hero appearance & class profile (configured in Character Creator, persisted by SaveManager).
var hero_profile: Dictionary = {
	"name": "Aric",
	"body_type": "male",          # "male" | "female"
	"skin_tone": "light",         # "light" | "dark"
	"hairstyle": "Hair_SimpleParted", # "None" or hairstyle gltf basename
	"has_beard": false,
	"hair_color": "#4a3321",
	"outfit": "ranger",           # "peasant" | "ranger"
	"outfit_variant": 1,          # 1 | 2
	"show_hood": false,
	"show_pauldrons": true,
	"hero_class": "vanguard",     # key in CLASS_CATALOG
}

## Runtime ARPG stats & inventory
var max_hp: float = 120.0
var hp: float = 120.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var max_mana: float = 50.0
var mana: float = 50.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100
var gold: int = 25
var potions: int = 3
var enemies_defeated: int = 0

var unlocked_weapons: Array[String] = ["sword_a"]
var equipped_weapon_id: String = "sword_a"
var equipped_offhand_id: String = "shield_a"
var completed_quests: Array[String] = []


func apply_new_hero_profile(profile: Dictionary) -> void:
	hero_profile = profile.duplicate(true)
	var class_id: String = str(hero_profile.get("hero_class", "vanguard"))
	var cls: Dictionary = CLASS_CATALOG.get(class_id, CLASS_CATALOG["vanguard"]) as Dictionary

	max_hp = float(cls.get("base_hp", 100.0))
	hp = max_hp
	max_stamina = float(cls.get("base_stamina", 100.0))
	stamina = max_stamina
	max_mana = float(cls.get("base_mana", 60.0))
	mana = max_mana

	level = 1
	xp = 0
	xp_to_next = 100
	gold = 25
	potions = 3
	enemies_defeated = 0
	completed_quests.clear()

	var starter_w: String = str(cls.get("starter_weapon", "sword_a"))
	unlocked_weapons = [starter_w]
	equipped_weapon_id = starter_w
	equipped_offhand_id = str(cls.get("starter_offhand", ""))

	hero_profile_changed.emit()
	stats_changed.emit()
	weapon_changed.emit(get_equipped_weapon())


func get_equipped_weapon() -> Dictionary:
	if WEAPON_CATALOG.has(equipped_weapon_id):
		return WEAPON_CATALOG[equipped_weapon_id] as Dictionary
	return WEAPON_CATALOG["sword_a"] as Dictionary


func get_attack_damage(multiplier: float = 1.0) -> int:
	var w: Dictionary = get_equipped_weapon()
	var base: float = float(w.get("damage", 18)) + float((level - 1) * 5)
	return int(round(base * multiplier))


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	gold_changed.emit(gold)


func add_potion(amount: int = 1) -> void:
	potions = maxi(0, potions + amount)
	potion_changed.emit(potions)


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.45))
		max_hp += 18.0
		max_stamina += 6.0
		max_mana += 10.0
		hp = max_hp
		stamina = max_stamina
		mana = max_mana
		AudioManager.play_sfx("level_up")
		level_up.emit(level)
		notify("LEVEL UP! You reached Level %d!" % level)
	stats_changed.emit()


func to_save_dict() -> Dictionary:
	return {
		"hero_profile": hero_profile.duplicate(true),
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"max_hp": max_hp,
		"hp": hp,
		"max_stamina": max_stamina,
		"max_mana": max_mana,
		"gold": gold,
		"potions": potions,
		"enemies_defeated": enemies_defeated,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"equipped_weapon_id": equipped_weapon_id,
		"equipped_offhand_id": equipped_offhand_id,
		"completed_quests": completed_quests.duplicate(),
	}


func from_save_dict(data: Dictionary) -> void:
	if data.has("hero_profile") and data["hero_profile"] is Dictionary:
		hero_profile = (data["hero_profile"] as Dictionary).duplicate(true)
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	xp_to_next = int(data.get("xp_to_next", 100))
	max_hp = float(data.get("max_hp", 100.0))
	hp = float(data.get("hp", max_hp))
	max_stamina = float(data.get("max_stamina", 100.0))
	stamina = max_stamina
	max_mana = float(data.get("max_mana", 60.0))
	mana = max_mana
	gold = int(data.get("gold", 25))
	potions = int(data.get("potions", 3))
	enemies_defeated = int(data.get("enemies_defeated", 0))

	unlocked_weapons.clear()
	var saved_weapons: Array = data.get("unlocked_weapons", ["sword_a"]) as Array
	for item in saved_weapons:
		unlocked_weapons.append(str(item))
	if unlocked_weapons.is_empty():
		unlocked_weapons.append("sword_a")

	equipped_weapon_id = str(data.get("equipped_weapon_id", unlocked_weapons[0]))
	equipped_offhand_id = str(data.get("equipped_offhand_id", ""))

	completed_quests.clear()
	var saved_quests: Array = data.get("completed_quests", []) as Array
	for q in saved_quests:
		completed_quests.append(str(q))

	hero_profile_changed.emit()
	stats_changed.emit()
	weapon_changed.emit(get_equipped_weapon())


func notify(text: String) -> void:
	notification_requested.emit(text)


func set_interact_prompt(prompt: String) -> void:
	interact_prompt_changed.emit(prompt)
