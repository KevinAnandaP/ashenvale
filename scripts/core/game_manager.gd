extends Node
## Global ARPG state manager: hero appearance profile, starter classes,
## multi-archetype KayKit weapon catalog, stats, inventory, and event signals.

signal hero_profile_changed
signal stats_changed
signal gold_changed(new_gold: int)
signal potion_changed(new_count: int)
signal weapon_changed(weapon_data: Dictionary)
signal offhand_changed(offhand_id: String)
signal loadout_changed
signal flask_changed(charges: int, max_charges: int)
signal level_up(new_level: int)
signal notification_requested(text: String)
signal interact_prompt_changed(prompt: String)
signal player_died
signal boss_encounter_started(boss_name: String, boss_title: String, hp: float, max_hp: float)
signal boss_hp_updated(hp: float, max_hp: float, phase: int)
signal boss_break_updated(break_val: float, break_max: float, is_broken: bool, recovery_ratio: float)
signal boss_encounter_ended(victory: bool, boss_name: String)
signal boss_defeated_changed(boss_id: String)

const BASE_MAX_FLASKS := 5

## Full Souls-Like Attunement Skill Catalog (Max 2 Combat Skills + Max 2 Grimoire Spells equipped at once!).
const COMBAT_SKILL_ORDER: PackedStringArray = [
	"cyclone_slash",
	"phantom_lunge",
	"guardbreaker_slam",
	"ignis_fireball",
	"stormcall",
]

const SPELL_SKILL_ORDER: PackedStringArray = [
	"aegis_blessing",
	"arcane_mend",
	"windstep_haste",
	"void_singularity",
]

const SKILL_CATALOG: Dictionary = {
	# --- COMBAT / WEAPON ARTS (Slots 1 & 2: [1]/[2] or LT+X / LT+Y) ---
	"cyclone_slash": {
		"id": "cyclone_slash", "name": "Cyclone Slash", "short_name": "Cyclone",
		"slot_type": "combat", "requires_melee": true, "requires_book": false,
		"cost_type": "stamina", "cost": 65.0, "cooldown": 6.0,
		"color": Color(1.0, 0.72, 0.34),
		"description": "360-deg twin whirlwind cleave (2.95x total AoE) that carves through surrounded packs.",
	},
	"phantom_lunge": {
		"id": "phantom_lunge", "name": "Phantom Lunge", "short_name": "Lunge",
		"slot_type": "combat", "requires_melee": true, "requires_book": false,
		"cost_type": "stamina", "cost": 70.0, "cooldown": 7.0,
		"color": Color(0.56, 0.94, 1.0),
		"description": "High-speed dash thrust with brief i-frames into a high-crit cross-cut finisher.",
	},
	"guardbreaker_slam": {
		"id": "guardbreaker_slam", "name": "Guardbreaker Slam", "short_name": "Breaker",
		"slot_type": "combat", "requires_melee": true, "requires_book": false,
		"cost_type": "stamina", "cost": 85.0, "cooldown": 8.5,
		"color": Color(1.0, 0.50, 0.26),
		"description": "Crushing 5m shockwave slam (2.75x DMG) dealing massive bonus Guard Break damage.",
	},
	"ignis_fireball": {
		"id": "ignis_fireball", "name": "Ignis Fireball", "short_name": "Ignis",
		"slot_type": "combat", "requires_melee": false, "requires_book": false,
		"cost_type": "mana", "cost": 36.0, "cooldown": 6.0,
		"color": Color(1.0, 0.56, 0.22),
		"description": "Hurl an explosive fire sphere (2.35x AoE) usable with any weapon.",
	},
	"stormcall": {
		"id": "stormcall", "name": "Stormcall", "short_name": "Storm",
		"slot_type": "combat", "requires_melee": false, "requires_book": false,
		"cost_type": "mana", "cost": 48.0, "cooldown": 9.0,
		"color": Color(0.48, 0.90, 1.0),
		"description": "Call sky lightning onto targets (2.55x AoE) and wrap yourself in a 4.5s Electric Shield.",
	},
	# --- GRIMOIRE SPELLS (Requires Spellbook off-hand! Slots 3 & 4: [3]/[4] or LT+B / LT+A) ---
	"aegis_blessing": {
		"id": "aegis_blessing", "name": "Aegis Blessing", "short_name": "Aegis",
		"slot_type": "spell", "requires_melee": false, "requires_book": true,
		"cost_type": "mana", "cost": 65.0, "cooldown": 10.0,
		"color": Color(1.0, 0.88, 0.40),
		"description": "20s Sanctified Buff (10s CD): Shield Barrier + 30% DR, HP Regen, +35% ATK & Wide Parry Window!",
	},
	"arcane_mend": {
		"id": "arcane_mend", "name": "Arcane Mend", "short_name": "Mend",
		"slot_type": "spell", "requires_melee": false, "requires_book": true,
		"cost_type": "mana", "cost": 42.0, "cooldown": 9.0,
		"color": Color(0.56, 0.98, 0.64),
		"description": "Channel golden runes to restore 40% Max HP (scales with Grimoire Spell Power).",
	},
	"windstep_haste": {
		"id": "windstep_haste", "name": "Windstep Haste", "short_name": "Haste",
		"slot_type": "spell", "requires_melee": false, "requires_book": true,
		"cost_type": "mana", "cost": 38.0, "cooldown": 12.0,
		"color": Color(0.46, 0.96, 0.84),
		"description": "7s burst of +35% Move Speed, +20% Cast Speed, and 2x Stamina Regeneration.",
	},
	"void_singularity": {
		"id": "void_singularity", "name": "Void Singularity", "short_name": "Vortex",
		"slot_type": "spell", "requires_melee": false, "requires_book": true,
		"cost_type": "mana", "cost": 58.0, "cooldown": 12.0,
		"color": Color(0.84, 0.58, 1.0),
		"description": "Unleash a 5.5m arcane vortex (2.85x DMG) that siphons +25 MP back on enemy hit.",
	},
}

## Starter classes selectable in Character Creation (Milestone 2).
const CLASS_CATALOG: Dictionary = {
	"vanguard": {
		"name": "Vanguard",
		"description": "Balanced blade-and-shield defender with high vitality.",
		"starter_weapon": "sword_a",
		"starter_offhand": "shield_a",
		"starter_outfit": "ranger",
		"base_hp": 120.0,
		"base_stamina": 500.0,
		"base_mana": 200.0,
	},
	"ranger": {
		"name": "Ranger",
		"description": "Agile woodland hunter armed with longbow and swift rolls.",
		"starter_weapon": "bow_a",
		"starter_offhand": "",
		"starter_outfit": "ranger",
		"base_hp": 95.0,
		"base_stamina": 500.0,
		"base_mana": 200.0,
	},
	"arcanist": {
		"name": "Arcanist",
		"description": "Wielder of elemental fire and lightning from ancient woods.",
		"starter_weapon": "staff_a",
		"starter_offhand": "grimoire_a",
		"starter_outfit": "peasant",
		"base_hp": 85.0,
		"base_stamina": 500.0,
		"base_mana": 200.0,
	},
	"warden": {
		"name": "Warden",
		"description": "Heavy-hitting woodsman crushing foes with axe and hammer.",
		"starter_weapon": "axe_a",
		"starter_offhand": "",
		"starter_outfit": "peasant",
		"base_hp": 115.0,
		"base_stamina": 500.0,
		"base_mana": 200.0,
	},
}

## Full Zero-Waste KayKit Fantasy Weapons Catalog (22 playable weapons across 6 combat archetypes!).
## Remaining display/ammo models (arrow_A/B, bow_A/B unstrung, fistweapon_A/B_stacked) are used as live projectiles & Outpost rack props!
const WEAPON_CATALOG: Dictionary = {
	# --- 1H SWORDS & KATANA & GREATSWORD (melee: crisp 3-hit seamless slash combos + signature heavies) ---
	"sword_a": {
		"id": "sword_a", "name": "Iron Shortsword", "archetype": "melee", "style": "sword", "rarity": "Common",
		"model": "res://assets/models/weapons/sword_A.gltf", "damage": 18, "range": 2.4, "cost": 0,
	},
	"sword_b": {
		"id": "sword_b", "name": "Knight's Broadsword", "archetype": "melee", "style": "sword", "rarity": "Uncommon",
		"model": "res://assets/models/weapons/sword_B.gltf", "damage": 25, "range": 2.6, "cost": 55,
	},
	"sword_c": {
		"id": "sword_c", "name": "Ranger Katana", "archetype": "melee", "style": "katana", "rarity": "Rare",
		"model": "res://assets/models/weapons/sword_C.gltf", "damage": 33, "range": 2.75, "cost": 90,
	},
	"sword_d": {
		"id": "sword_d", "name": "Gilded Claymore", "archetype": "melee", "style": "sword", "rarity": "Epic",
		"model": "res://assets/models/weapons/sword_D.gltf", "damage": 42, "range": 2.9, "cost": 145,
	},
	"sword_e": {
		"id": "sword_e", "name": "Ashen Runeblade", "archetype": "melee", "style": "greatsword", "rarity": "Legendary",
		"model": "res://assets/models/weapons/sword_E.gltf", "damage": 54, "range": 3.15, "cost": 220,
	},
	# --- DAGGERS (dagger: blistering 4-hit rogue flurry + shadowstep lunge heavy) ---
	"dagger_a": {
		"id": "dagger_a", "name": "Hunter's Dagger", "archetype": "dagger", "style": "dagger", "rarity": "Common",
		"model": "res://assets/models/weapons/dagger_A.gltf", "damage": 16, "range": 2.1, "cost": 35,
	},
	"dagger_b": {
		"id": "dagger_b", "name": "Nightfang Kris", "archetype": "dagger", "style": "dagger", "rarity": "Rare",
		"model": "res://assets/models/weapons/dagger_B.gltf", "damage": 29, "range": 2.2, "cost": 85,
	},
	# --- FIST & CLAW WEAPONS (fist: dual-wield Jab -> Cross -> Hook + smash/feral rip heavy) ---
	"fist_a": {
		"id": "fist_a", "name": "Iron Knuckles", "archetype": "fist", "style": "fist", "rarity": "Uncommon",
		"model": "res://assets/models/weapons/fistweapon_A.gltf", "damage": 21, "range": 2.05, "cost": 50,
	},
	"fist_b": {
		"id": "fist_b", "name": "Cinder Claw Gauntlet", "archetype": "fist", "style": "claw", "rarity": "Epic",
		"model": "res://assets/models/weapons/fistweapon_B.gltf", "damage": 38, "range": 2.2, "cost": 140,
	},
	# --- HEAVY WEAPONS (distinct Axe, Hammer, Spear & Halberd movesets!) ---
	"axe_a": {
		"id": "axe_a", "name": "Woodcutter's Axe", "archetype": "heavy", "style": "axe", "rarity": "Common",
		"model": "res://assets/models/weapons/axe_A.gltf", "damage": 24, "range": 2.6, "cost": 0,
	},
	"axe_b": {
		"id": "axe_b", "name": "Badlands Cleaver", "archetype": "heavy", "style": "axe", "rarity": "Rare",
		"model": "res://assets/models/weapons/axe_B.gltf", "damage": 36, "range": 2.8, "cost": 100,
	},
	"axe_c": {
		"id": "axe_c", "name": "Warden Greataxe", "archetype": "heavy", "style": "axe", "rarity": "Epic",
		"model": "res://assets/models/weapons/axe_C.gltf", "damage": 48, "range": 3.0, "cost": 175,
	},
	"hammer_a": {
		"id": "hammer_a", "name": "Outpost Maul", "archetype": "heavy", "style": "hammer", "rarity": "Uncommon",
		"model": "res://assets/models/weapons/hammer_A.gltf", "damage": 28, "range": 2.6, "cost": 65,
	},
	"hammer_b": {
		"id": "hammer_b", "name": "Crag Warhammer", "archetype": "heavy", "style": "hammer", "rarity": "Rare",
		"model": "res://assets/models/weapons/hammer_B.gltf", "damage": 42, "range": 2.8, "cost": 135,
	},
	"hammer_c": {
		"id": "hammer_c", "name": "Titan Sunhammer", "archetype": "heavy", "style": "hammer", "rarity": "Legendary",
		"model": "res://assets/models/weapons/hammer_C.gltf", "damage": 56, "range": 3.0, "cost": 230,
	},
	"spear_a": {
		"id": "spear_a", "name": "Wildwood Spear", "archetype": "heavy", "style": "spear", "rarity": "Rare",
		"model": "res://assets/models/weapons/spear_A.gltf", "damage": 35, "range": 3.35, "cost": 95,
	},
	"halberd": {
		"id": "halberd", "name": "Outpost Halberd", "archetype": "heavy", "style": "halberd", "rarity": "Legendary",
		"model": "res://assets/models/weapons/halberd.gltf", "damage": 54, "range": 3.45, "cost": 220,
	},
	# --- RANGED BOWS (ranged: aimed archer stance, quick-shot + 3-arrow fiery volley) ---
	"bow_a": {
		"id": "bow_a", "name": "Ashwood Bow", "archetype": "ranged", "style": "bow", "rarity": "Common",
		"model": "res://assets/models/weapons/bow_A_withString.gltf", "damage": 20, "range": 28.0, "cost": 0,
	},
	"bow_b": {
		"id": "bow_b", "name": "Grove Recurve Bow", "archetype": "ranged", "style": "bow", "rarity": "Epic",
		"model": "res://assets/models/weapons/bow_B_withString.gltf", "damage": 38, "range": 34.0, "cost": 130,
	},
	# --- MAGIC STAVES & WANDS (each has its own unique elemental power!) ---
	"staff_a": {
		"id": "staff_a", "name": "Elderwood Staff", "archetype": "magic", "style": "staff_nature", "rarity": "Common",
		"model": "res://assets/models/weapons/staff_A.gltf", "damage": 24, "range": 22.0, "cost": 0,
	},
	"staff_b": {
		"id": "staff_b", "name": "Starlight Staff", "archetype": "magic", "style": "staff_star", "rarity": "Epic",
		"model": "res://assets/models/weapons/staff_B.gltf", "damage": 44, "range": 28.0, "cost": 155,
	},
	"wand_a": {
		"id": "wand_a", "name": "Ember Wand", "archetype": "magic", "style": "wand_ember", "rarity": "Rare",
		"model": "res://assets/models/weapons/wand_A.gltf", "damage": 30, "range": 22.0, "cost": 75,
	},
}

const SHIELD_CATALOG: Dictionary = {
	"shield_a": {"id": "shield_a", "name": "Oak Buckler", "kind": "shield", "model": "res://assets/models/weapons/shield_A.gltf", "defense": 6, "cost": 0},
	"shield_b": {"id": "shield_b", "name": "Iron Kite Shield", "kind": "shield", "model": "res://assets/models/weapons/shield_B.gltf", "defense": 12, "cost": 70},
	"shield_c": {"id": "shield_c", "name": "Warden Heater Shield", "kind": "shield", "model": "res://assets/models/weapons/shield_C.gltf", "defense": 18, "cost": 140},
	"shield_wood": {"id": "shield_wood", "name": "Outpost Round Shield", "kind": "shield", "model": "res://assets/models/props/Shield_Wooden.gltf", "defense": 9, "cost": 45},
	"grimoire_a": {"id": "grimoire_a", "name": "Wildwood Grimoire", "kind": "book", "spell_power": 1.15, "model": "res://assets/models/props/Book_5.gltf", "defense": 2, "cost": 0},
	"grimoire_b": {"id": "grimoire_b", "name": "Starweaver Codex", "kind": "book", "spell_power": 1.25, "model": "res://assets/models/props/Book_7.gltf", "defense": 4, "cost": 120},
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
var max_stamina: float = 500.0
var stamina: float = 500.0
var max_mana: float = 200.0
var mana: float = 200.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100
var gold: int = 25
var max_potions: int = BASE_MAX_FLASKS
var potions: int = BASE_MAX_FLASKS
var enemies_defeated: int = 0

var unlocked_weapons: Array[String] = ["sword_a"]
var unlocked_offhands: Array[String] = ["shield_a"]
var equipped_weapon_id: String = "sword_a"
var equipped_offhand_id: String = "shield_a"
var equipped_combat_skills: Array[String] = ["cyclone_slash", "guardbreaker_slam"]
var equipped_spell_skills: Array[String] = ["aegis_blessing", "arcane_mend"]
var completed_quests: Array[String] = []
var opened_chests: Array[String] = []
var defeated_bosses: Array[String] = []

# Saved open-world checkpoint state (exact resume on Continue!)
var has_saved_world_state: bool = false
var saved_player_pos := Vector3(0.0, 0.5, 5.5)
var saved_camera_yaw: float = 0.0
var saved_facing_yaw: float = 0.0
var saved_time_of_day: float = 0.36
var saved_torch_on: bool = false
var saved_weapons_sheathed: bool = false


func apply_new_hero_profile(profile: Dictionary) -> void:
	hero_profile = profile.duplicate(true)
	var class_id: String = str(hero_profile.get("hero_class", "vanguard"))
	var cls: Dictionary = CLASS_CATALOG.get(class_id, CLASS_CATALOG["vanguard"]) as Dictionary

	max_hp = float(cls.get("base_hp", 100.0))
	hp = max_hp
	max_stamina = float(cls.get("base_stamina", 500.0))
	stamina = max_stamina
	max_mana = float(cls.get("base_mana", 200.0))
	mana = max_mana

	level = 1
	xp = 0
	xp_to_next = 100
	gold = 25
	max_potions = BASE_MAX_FLASKS
	potions = max_potions
	enemies_defeated = 0
	match class_id:
		"arcanist":
			equipped_combat_skills = ["ignis_fireball", "stormcall"]
			equipped_spell_skills = ["aegis_blessing", "void_singularity"]
		"ranger":
			equipped_combat_skills = ["ignis_fireball", "stormcall"]
			equipped_spell_skills = ["windstep_haste", "arcane_mend"]
		"warden":
			equipped_combat_skills = ["guardbreaker_slam", "phantom_lunge"]
			equipped_spell_skills = ["aegis_blessing", "windstep_haste"]
		_:
			equipped_combat_skills = ["cyclone_slash", "guardbreaker_slam"]
			equipped_spell_skills = ["aegis_blessing", "arcane_mend"]
	completed_quests.clear()
	opened_chests.clear()
	defeated_bosses.clear()
	has_saved_world_state = false
	saved_player_pos = Vector3(0.0, 0.5, 5.5)
	saved_camera_yaw = 0.0
	saved_facing_yaw = 0.0
	saved_time_of_day = 0.36
	saved_torch_on = false
	saved_weapons_sheathed = false

	var starter_w: String = str(cls.get("starter_weapon", "sword_a"))
	var starter_off: String = str(cls.get("starter_offhand", ""))
	unlocked_weapons = [starter_w]
	unlocked_offhands = []
	if not starter_off.is_empty():
		unlocked_offhands.append(starter_off)
	equipped_weapon_id = starter_w
	equipped_offhand_id = starter_off

	hero_profile_changed.emit()
	stats_changed.emit()
	weapon_changed.emit(get_equipped_weapon())
	offhand_changed.emit(equipped_offhand_id)
	loadout_changed.emit()
	potion_changed.emit(potions)
	flask_changed.emit(potions, max_potions)


func get_skill_data(skill_id: String) -> Dictionary:
	if SKILL_CATALOG.has(skill_id):
		return SKILL_CATALOG[skill_id] as Dictionary
	return {}


func get_equipped_skill_id(slot_index: int) -> String:
	if slot_index == 0 and equipped_combat_skills.size() > 0:
		return equipped_combat_skills[0]
	if slot_index == 1 and equipped_combat_skills.size() > 1:
		return equipped_combat_skills[1]
	if slot_index == 2 and equipped_spell_skills.size() > 0:
		return equipped_spell_skills[0]
	if slot_index == 3 and equipped_spell_skills.size() > 1:
		return equipped_spell_skills[1]
	return ""


func set_combat_skill(slot_idx: int, skill_id: String) -> void:
	if slot_idx < 0 or slot_idx > 1 or not SKILL_CATALOG.has(skill_id):
		return
	var sdata: Dictionary = SKILL_CATALOG[skill_id] as Dictionary
	if str(sdata.get("slot_type", "")) != "combat":
		return
	while equipped_combat_skills.size() < 2:
		equipped_combat_skills.append(COMBAT_SKILL_ORDER[equipped_combat_skills.size()])
	var other_idx: int = 1 - slot_idx
	if equipped_combat_skills[other_idx] == skill_id:
		equipped_combat_skills[other_idx] = equipped_combat_skills[slot_idx]
	equipped_combat_skills[slot_idx] = skill_id
	loadout_changed.emit()


func set_spell_skill(slot_idx: int, skill_id: String) -> void:
	if slot_idx < 0 or slot_idx > 1 or not SKILL_CATALOG.has(skill_id):
		return
	var sdata: Dictionary = SKILL_CATALOG[skill_id] as Dictionary
	if str(sdata.get("slot_type", "")) != "spell":
		return
	while equipped_spell_skills.size() < 2:
		equipped_spell_skills.append(SPELL_SKILL_ORDER[equipped_spell_skills.size()])
	var other_idx: int = 1 - slot_idx
	if equipped_spell_skills[other_idx] == skill_id:
		equipped_spell_skills[other_idx] = equipped_spell_skills[slot_idx]
	equipped_spell_skills[slot_idx] = skill_id
	loadout_changed.emit()


func get_equipped_weapon() -> Dictionary:
	if WEAPON_CATALOG.has(equipped_weapon_id):
		return WEAPON_CATALOG[equipped_weapon_id] as Dictionary
	return WEAPON_CATALOG["sword_a"] as Dictionary


func get_attack_damage(multiplier: float = 1.0) -> int:
	var w: Dictionary = get_equipped_weapon()
	var base: float = float(w.get("damage", 18)) + float((level - 1) * 5)
	return int(round(base * multiplier))


func has_book_equipped() -> bool:
	if equipped_offhand_id.is_empty() or not SHIELD_CATALOG.has(equipped_offhand_id):
		return false
	var sdata: Dictionary = SHIELD_CATALOG[equipped_offhand_id] as Dictionary
	return str(sdata.get("kind", "")) == "book"


func get_spell_power_mult() -> float:
	if not has_book_equipped():
		return 1.0
	var sdata: Dictionary = SHIELD_CATALOG[equipped_offhand_id] as Dictionary
	return float(sdata.get("spell_power", 1.15))


func unlock_weapon(weapon_id: String, auto_equip: bool = false) -> bool:
	if not WEAPON_CATALOG.has(weapon_id):
		return false
	var added: bool = false
	if not unlocked_weapons.has(weapon_id):
		unlocked_weapons.append(weapon_id)
		added = true
	if auto_equip:
		equip_weapon(weapon_id)
	return added


func unlock_offhand(offhand_id: String, auto_equip: bool = false) -> bool:
	if not SHIELD_CATALOG.has(offhand_id):
		return false
	var added: bool = false
	if not unlocked_offhands.has(offhand_id):
		unlocked_offhands.append(offhand_id)
		added = true
	if auto_equip:
		equip_offhand(offhand_id)
	return added


func equip_weapon(weapon_id: String) -> void:
	if not WEAPON_CATALOG.has(weapon_id):
		return
	if not unlocked_weapons.has(weapon_id):
		unlocked_weapons.append(weapon_id)
	equipped_weapon_id = weapon_id
	weapon_changed.emit(get_equipped_weapon())


func equip_offhand(offhand_id: String) -> void:
	if offhand_id.is_empty():
		equipped_offhand_id = ""
		offhand_changed.emit("")
		return
	if not SHIELD_CATALOG.has(offhand_id):
		return
	if not unlocked_offhands.has(offhand_id):
		unlocked_offhands.append(offhand_id)
	equipped_offhand_id = offhand_id
	offhand_changed.emit(equipped_offhand_id)


func cycle_weapon() -> Dictionary:
	if unlocked_weapons.is_empty():
		return get_equipped_weapon()
	var idx: int = unlocked_weapons.find(equipped_weapon_id)
	var next_idx: int = (idx + 1) % unlocked_weapons.size()
	equip_weapon(unlocked_weapons[next_idx])
	return get_equipped_weapon()


func cycle_offhand() -> String:
	if unlocked_offhands.is_empty():
		return ""
	var options: Array[String] = unlocked_offhands.duplicate()
	options.append("") # Allow unequipping offhand
	var idx: int = options.find(equipped_offhand_id)
	var next_idx: int = (idx + 1) % options.size()
	equip_offhand(options[next_idx])
	return equipped_offhand_id


func use_health_potion() -> bool:
	if potions <= 0:
		notify("Crimson Flask empty! Rest at Outpost Fire or a Shrine to refill.")
		return false
	if hp >= max_hp - 0.5:
		notify("Health is already full!")
		return false
	potions -= 1
	var heal_amt: float = round(max_hp * 0.50)
	hp = minf(max_hp, hp + heal_amt)
	potion_changed.emit(potions)
	flask_changed.emit(potions, max_potions)
	stats_changed.emit()
	notify("Crimson Flask restored +%d HP (%d/%d left)" % [int(heal_amt), potions, max_potions])
	return true


func refill_flasks() -> void:
	potions = max_potions
	potion_changed.emit(potions)
	flask_changed.emit(potions, max_potions)


func rest_at_bonfire() -> void:
	hp = max_hp
	stamina = max_stamina
	mana = max_mana
	refill_flasks()
	stats_changed.emit()


func is_chest_opened(chest_id: String) -> bool:
	return opened_chests.has(chest_id)


func mark_chest_opened(chest_id: String) -> void:
	if not opened_chests.has(chest_id):
		opened_chests.append(chest_id)


func is_boss_defeated(boss_id: String) -> bool:
	return defeated_bosses.has(boss_id)


func mark_boss_defeated(boss_id: String) -> void:
	if not boss_id.is_empty() and not defeated_bosses.has(boss_id):
		defeated_bosses.append(boss_id)
		boss_defeated_changed.emit(boss_id)


func record_enemy_kill(xp_reward: int) -> void:
	enemies_defeated += 1
	if xp_reward > 0:
		add_xp(xp_reward)


func restore_full_vitals() -> void:
	hp = max_hp
	stamina = max_stamina
	mana = max_mana
	refill_flasks()
	stats_changed.emit()


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	gold_changed.emit(gold)


func add_potion(amount: int = 1) -> void:
	if potions >= max_potions:
		add_gold(15 * amount)
		return
	potions = mini(max_potions, maxi(0, potions + amount))
	potion_changed.emit(potions)
	flask_changed.emit(potions, max_potions)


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


## Snapshots live player position, camera/facing angles, torch/sheath state, and time of day from the active world.
func capture_live_world_state() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var player_node: Node = tree.get_first_node_in_group("player")
	if player_node is Node3D and is_instance_valid(player_node):
		saved_player_pos = (player_node as Node3D).global_position
		if player_node.has_method("get_camera_yaw"):
			saved_camera_yaw = float(player_node.call("get_camera_yaw"))
		if player_node.has_method("get_facing_yaw"):
			saved_facing_yaw = float(player_node.call("get_facing_yaw"))
		if player_node.has_method("is_torch_enabled"):
			saved_torch_on = bool(player_node.call("is_torch_enabled"))
		if player_node.has_method("is_weapons_sheathed"):
			saved_weapons_sheathed = bool(player_node.call("is_weapons_sheathed"))
		has_saved_world_state = true
	var world_node: Node = tree.get_first_node_in_group("open_world")
	if world_node != null and is_instance_valid(world_node) and world_node.has_method("get_time_of_day"):
		saved_time_of_day = float(world_node.call("get_time_of_day"))


func to_save_dict() -> Dictionary:
	return {
		"hero_profile": hero_profile.duplicate(true),
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"max_hp": max_hp,
		"hp": hp,
		"max_stamina": max_stamina,
		"stamina": stamina,
		"max_mana": max_mana,
		"mana": mana,
		"gold": gold,
		"max_potions": max_potions,
		"potions": potions,
		"enemies_defeated": enemies_defeated,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"unlocked_offhands": unlocked_offhands.duplicate(),
		"equipped_weapon_id": equipped_weapon_id,
		"equipped_offhand_id": equipped_offhand_id,
		"equipped_combat_skills": equipped_combat_skills.duplicate(),
		"equipped_spell_skills": equipped_spell_skills.duplicate(),
		"completed_quests": completed_quests.duplicate(),
		"opened_chests": opened_chests.duplicate(),
		"defeated_bosses": defeated_bosses.duplicate(),
		"has_saved_world_state": has_saved_world_state,
		"player_pos": [saved_player_pos.x, saved_player_pos.y, saved_player_pos.z],
		"camera_yaw": saved_camera_yaw,
		"facing_yaw": saved_facing_yaw,
		"time_of_day": saved_time_of_day,
		"torch_on": saved_torch_on,
		"weapons_sheathed": saved_weapons_sheathed,
	}


func from_save_dict(data: Dictionary) -> void:
	if data.has("hero_profile") and data["hero_profile"] is Dictionary:
		hero_profile = (data["hero_profile"] as Dictionary).duplicate(true)
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	xp_to_next = int(data.get("xp_to_next", 100))
	max_hp = float(data.get("max_hp", 100.0))
	hp = clampf(float(data.get("hp", max_hp)), 1.0, max_hp)
	var saved_max_st: float = float(data.get("max_stamina", 500.0))
	max_stamina = maxf(saved_max_st, 500.0)
	var saved_st: float = float(data.get("stamina", max_stamina))
	stamina = max_stamina if saved_max_st < 500.0 else clampf(saved_st, 0.0, max_stamina)
	var saved_max_mn: float = float(data.get("max_mana", 200.0))
	max_mana = maxf(saved_max_mn, 200.0)
	var saved_mn: float = float(data.get("mana", max_mana))
	mana = max_mana if saved_max_mn < 200.0 else clampf(saved_mn, 0.0, max_mana)
	gold = int(data.get("gold", 25))
	max_potions = maxi(BASE_MAX_FLASKS, int(data.get("max_potions", BASE_MAX_FLASKS)))
	potions = clampi(int(data.get("potions", max_potions)), 0, max_potions)
	enemies_defeated = int(data.get("enemies_defeated", 0))

	unlocked_weapons.clear()
	var saved_weapons: Array = data.get("unlocked_weapons", ["sword_a"]) as Array
	for item in saved_weapons:
		var wid: String = str(item)
		if WEAPON_CATALOG.has(wid) and not unlocked_weapons.has(wid):
			unlocked_weapons.append(wid)
	if unlocked_weapons.is_empty():
		unlocked_weapons.append("sword_a")

	unlocked_offhands.clear()
	var saved_off: Array = data.get("unlocked_offhands", []) as Array
	for item in saved_off:
		var oid: String = str(item)
		if SHIELD_CATALOG.has(oid) and not unlocked_offhands.has(oid):
			unlocked_offhands.append(oid)

	equipped_weapon_id = str(data.get("equipped_weapon_id", unlocked_weapons[0]))
	if not WEAPON_CATALOG.has(equipped_weapon_id):
		equipped_weapon_id = unlocked_weapons[0]
	equipped_offhand_id = str(data.get("equipped_offhand_id", ""))
	if not equipped_offhand_id.is_empty() and not unlocked_offhands.has(equipped_offhand_id):
		unlocked_offhands.append(equipped_offhand_id)

	equipped_combat_skills.clear()
	var saved_cs: Variant = data.get("equipped_combat_skills", null)
	if saved_cs is Array:
		for item in (saved_cs as Array):
			var sid: String = str(item)
			if SKILL_CATALOG.has(sid) and str((SKILL_CATALOG[sid] as Dictionary).get("slot_type", "")) == "combat" and not equipped_combat_skills.has(sid):
				equipped_combat_skills.append(sid)
	for def_c in ["cyclone_slash", "guardbreaker_slam"]:
		if equipped_combat_skills.size() >= 2:
			break
		if not equipped_combat_skills.has(def_c):
			equipped_combat_skills.append(def_c)

	equipped_spell_skills.clear()
	var saved_ss: Variant = data.get("equipped_spell_skills", null)
	if saved_ss is Array:
		for item in (saved_ss as Array):
			var sid: String = str(item)
			if SKILL_CATALOG.has(sid) and str((SKILL_CATALOG[sid] as Dictionary).get("slot_type", "")) == "spell" and not equipped_spell_skills.has(sid):
				equipped_spell_skills.append(sid)
	for def_s in ["aegis_blessing", "arcane_mend"]:
		if equipped_spell_skills.size() >= 2:
			break
		if not equipped_spell_skills.has(def_s):
			equipped_spell_skills.append(def_s)

	completed_quests.clear()
	var saved_quests: Array = data.get("completed_quests", []) as Array
	for q in saved_quests:
		completed_quests.append(str(q))

	opened_chests.clear()
	var saved_chests: Array = data.get("opened_chests", []) as Array
	for cid in saved_chests:
		opened_chests.append(str(cid))

	defeated_bosses.clear()
	var saved_bosses: Array = data.get("defeated_bosses", []) as Array
	for bid in saved_bosses:
		defeated_bosses.append(str(bid))

	has_saved_world_state = bool(data.get("has_saved_world_state", false))
	var p_arr: Variant = data.get("player_pos", null)
	if p_arr is Array and (p_arr as Array).size() >= 3:
		var pa: Array = p_arr as Array
		saved_player_pos = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	else:
		saved_player_pos = Vector3(0.0, 0.5, 5.5)
	saved_camera_yaw = float(data.get("camera_yaw", 0.0))
	saved_facing_yaw = float(data.get("facing_yaw", 0.0))
	saved_time_of_day = fposmod(float(data.get("time_of_day", 0.36)), 1.0)
	saved_torch_on = bool(data.get("torch_on", false))
	saved_weapons_sheathed = bool(data.get("weapons_sheathed", false))

	hero_profile_changed.emit()
	stats_changed.emit()
	weapon_changed.emit(get_equipped_weapon())
	offhand_changed.emit(equipped_offhand_id)
	loadout_changed.emit()
	potion_changed.emit(potions)
	flask_changed.emit(potions, max_potions)


func notify(text: String) -> void:
	notification_requested.emit(text)


func set_interact_prompt(prompt: String) -> void:
	interact_prompt_changed.emit(prompt)
