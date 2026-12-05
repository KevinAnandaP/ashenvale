class_name ModularCharacterRig
extends Node3D

signal footstep_planted(is_left: bool, intensity: float)
## Unified 65-bone Quaternius Character Rig supporting:
## - Male / Female base head, eyes, eyebrows, and hands (bone-weight filtered so outfits NEVER clip)
## - Light / Dark skin textures
## - Modular Peasant / Ranger outfits with 2 color variants + Hood & Pauldrons toggles
## - Rigged-to-Head-Bone Hairstyles + Beard with custom hair color tint
## - Properly scaled & oriented Right-hand (hand_r) and Left-hand (hand_l) KayKit weapon & shield sockets
## - Rock-solid crossfaded AnimationPlayer controller (Idle, Walk, Jog, Sprint, Block, Jump, Roll, 3-Hit Combo, Heavy, Cast)

const BASE_DIR := "res://assets/models/characters/base/"
const OUTFIT_DIR := "res://assets/models/characters/outfits/"
const HAIR_DIR := "res://assets/models/characters/hairstyles/"
const WEAPON_HD_SHADER_PATH := "res://assets/shaders/character/stylized_weapon_hd.gdshader"

static var _cached_weapon_shader: Shader = null
static var _cached_cloth_detail_normal: Texture2D = null
static var _cached_detail_weight_tex: Texture2D = null

const HAIRSTYLE_OPTIONS: Array[Dictionary] = [
	{"id": "Hair_SimpleParted", "label": "Parted"},
	{"id": "Hair_Long", "label": "Long"},
	{"id": "Hair_Buns", "label": "Twin Buns"},
	{"id": "Hair_Buzzed", "label": "Short Buzz"},
	{"id": "Hair_BuzzedFemale", "label": "Pixie Cut"},
	{"id": "None", "label": "Bald"},
]

const HAIR_COLORS: Array[Dictionary] = [
	{"name": "Chestnut", "hex": "#4a3321"},
	{"name": "Raven", "hex": "#1d1d22"},
	{"name": "Flaxen", "hex": "#d4ad57"},
	{"name": "Auburn", "hex": "#8c3520"},
	{"name": "Silver", "hex": "#c8ccd4"},
	{"name": "Forest", "hex": "#2f6b47"},
]

const STATE_CLIP_CANDIDATES: Dictionary = {
	"Idle": ["ual/Sword_Idle", "ual/Idle", "ual/Idle_Loop"],
	"Idle_Relaxed": ["ual/Idle", "ual/Idle_Loop", "ual/Sword_Idle"],
	"Idle_Torch": ["ual/Idle_Torch", "ual/Idle_Torch_Loop", "ual/Idle", "ual/Idle_Loop"],
	"Idle_Sword": ["ual/Sword_Idle", "ual/Idle", "ual/Idle_Loop"],
	"Idle_Bow": ["ual/Pistol_Idle", "ual/Pistol_Idle_Loop", "ual/Sword_Idle", "ual/Idle", "ual/Idle_Loop"],
	"Idle_Magic": ["ual/Spell_Simple_Idle", "ual/Spell_Simple_Idle_Loop", "ual/Idle", "ual/Idle_Loop", "ual/Sword_Idle"],
	"Walk": ["ual/Walk", "ual/Walk_Loop", "ual/Walk_Formal", "ual/Walk_Formal_Loop"],
	"Jog": ["ual/Jog_Fwd", "ual/Jog_Fwd_Loop", "ual/Walk", "ual/Walk_Loop"],
	"Sprint": ["ual/Sprint", "ual/Sprint_Loop", "ual/Jog_Fwd", "ual/Jog_Fwd_Loop"],
	"Block_Shield": ["ual/Idle_Shield", "ual/Idle_Shield_Loop", "ual/Shield_OneShot", "ual/Sword_Block"],
	"Block_Sword": ["ual/Sword_Block", "ual/Idle_Shield", "ual/Idle_Shield_Loop"],
	"Block": ["ual/Sword_Block", "ual/Idle_Shield", "ual/Idle_Shield_Loop"],
	"Block_Shield_Walk": ["ual/Block_Shield_Walk", "ual/Walk", "ual/Walk_Loop", "ual/Idle_Shield", "ual/Idle_Shield_Loop"],
	"Block_Sword_Walk": ["ual/Block_Sword_Walk", "ual/Walk", "ual/Walk_Loop", "ual/Sword_Block"],
	"Block_Walk": ["ual/Block_Shield_Walk", "ual/Block_Sword_Walk", "ual/Walk", "ual/Walk_Loop"],
	"Parry_Shield": ["ual/Shield_OneShot", "ual/Shield_Dash", "ual/Idle_Shield", "ual/Idle_Shield_Loop"],
	"Parry_Sword": ["ual/Sword_Regular_B", "ual/Sword_Block", "ual/Sword_Attack"],
	"Parry_Deflect": ["ual/Shield_OneShot", "ual/Sword_Regular_B", "ual/Sword_Block"],
	"Jump": ["ual/Jump", "ual/Jump_Loop", "ual/Jump_Start"],
	"Roll": ["ual/Roll"],
	# 1H Sword & Katana seamless chain + UAL2 native recovery follow-throughs
	"Attack_A": ["ual/Sword_Regular_A", "ual/Sword_Attack"],
	"Attack_B": ["ual/Sword_Regular_B", "ual/Sword_Attack"],
	"Attack_C": ["ual/Sword_Regular_C", "ual/Sword_Attack"],
	"Attack_A_Rec": ["ual/Sword_Regular_A_Rec", "ual/Sword_Idle"],
	"Attack_B_Rec": ["ual/Sword_Regular_B_Rec", "ual/Sword_Idle"],
	"Attack_Heavy": ["ual/Sword_Dash", "ual/Heavy_Overhead_Smash", "ual/Sword_Attack"],
	"Sword_Dash": ["ual/Sword_Dash", "ual/Heavy_Cleave_A"],
	"Sword_Spin": ["ual/Sword_Attack", "ual/Sword_Regular_C"],
	# Dagger agile flurry + hook + feral rip
	"Dagger_A": ["ual/Sword_Regular_A", "ual/Sword_Attack"],
	"Dagger_B": ["ual/Sword_Regular_B", "ual/Sword_Attack"],
	"Dagger_C": ["ual/Melee_Hook", "ual/Sword_Regular_C"],
	"Dagger_D": ["ual/Claw_Rip", "ual/Sword_Regular_C"],
	"Dagger_Heavy": ["ual/Sword_Dash", "ual/Melee_Hook"],
	# Fist & Claw brawler combos
	"Fist_A": ["ual/Punch_Jab", "ual/Melee_Hook"],
	"Fist_B": ["ual/Punch_Cross", "ual/Punch_Jab"],
	"Fist_C": ["ual/Melee_Hook", "ual/Punch_Cross"],
	"Fist_Heavy": ["ual/OverhandThrow", "ual/Claw_Rip"],
	"Claw_Rip": ["ual/Claw_Rip", "ual/Melee_Hook"],
	"Hook_Rec": ["ual/Melee_Hook_Rec", "ual/Sword_Idle"],
	# Heavy Weapons (distinct Axe, Hammer, Greatsword, Spear & Halberd clips!)
	"Heavy_A": ["ual/Heavy_Cleave_A", "ual/Sword_Attack"],
	"Heavy_B": ["ual/Heavy_Cleave_B", "ual/Sword_Regular_C"],
	"Heavy_Smash": ["ual/Heavy_Overhead_Smash", "ual/Sword_Heavy_Combo"],
	"Heavy_Heavy": ["ual/Heavy_Overhead_Smash", "ual/Sword_Heavy_Combo"],
	"Axe_Chop": ["ual/Axe_Overhead_Chop", "ual/Heavy_Cleave_A"],
	"Polearm_Sweep": ["ual/Heavy_Cleave_A", "ual/Sword_Attack"],
	"Polearm_Thrust": ["ual/Sword_Dash", "ual/Heavy_Cleave_A"],
	# Ranged Bows & Magic Staves/Wands
	"Bow_Shoot": ["ual/Pistol_Shoot", "ual/OverhandThrow"],
	"Bow_Heavy": ["ual/Bow_Volley_Draw", "ual/OverhandThrow", "ual/Pistol_Shoot"],
	"Spell_Light": ["ual/Spell_Simple_Shoot"],
	"Spell_Heavy": ["ual/OverhandThrow", "ual/Spell_Simple_Enter", "ual/Spell_Simple_Shoot"],
	"Spell_Channel": ["ual/Spell_Simple_Enter", "ual/Spell_Simple_Shoot"],
	# Skills & Shield Combat
	"Skill_Fire": ["ual/OverhandThrow", "ual/Spell_Simple_Shoot"],
	"Skill_Storm": ["ual/Spell_Simple_Enter", "ual/Spell_Simple_Shoot"],
	"Shield_Dash": ["ual/Shield_Dash", "ual/Shield_OneShot"],
	"Shield_Bash": ["ual/Shield_OneShot", "ual/Shield_Dash"],
	"Cast": ["ual/Spell_Simple_Shoot"],
	"Consume": ["ual/Consume"],
	"Chest_Open": ["ual/Chest_Open", "ual/Interact"],
	"Interact": ["ual/Interact"],
	"Hurt": ["ual/Hit_Chest"],
	"Death": ["ual/Death01"],
	"NPC_Talk": ["ual/Idle_Talking", "ual/Idle_Talking_Loop", "ual/Idle", "ual/Idle_Loop"],
	"NPC_FoldArms": ["ual/Idle_FoldArms", "ual/Idle_FoldArms_Loop", "ual/Idle", "ual/Idle_Loop"],
	"NPC_Work": ["ual/Fixing_Kneeling", "ual/Interact", "ual/Idle", "ual/Idle_Loop"],
	"NPC_Torch": ["ual/Idle_Torch", "ual/Idle_Torch_Loop", "ual/Idle", "ual/Idle_Loop"],
}

## Natural UAL2 recovery animations chained when stopping mid-combo while standing still!
const RECOVERY_CHAIN: Dictionary = {
	"Attack_A": "Attack_A_Rec",
	"Attack_B": "Attack_B_Rec",
	"Dagger_A": "Attack_A_Rec",
	"Dagger_B": "Attack_B_Rec",
	"Dagger_C": "Hook_Rec",
	"Fist_C": "Hook_Rec",
}

const LOOPING_STATES: PackedStringArray = ["Idle", "Walk", "Jog", "Sprint", "Block", "Block_Walk", "Jump", "NPC_Talk", "NPC_FoldArms", "NPC_Work", "NPC_Torch"]

var _rig_container: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null

var _right_hand_socket: BoneAttachment3D = null
var _left_hand_socket: BoneAttachment3D = null
var _back_socket: BoneAttachment3D = null
var _head_socket: BoneAttachment3D = null
var _right_weapon_node: Node3D = null
var _left_weapon_node: Node3D = null
var _torch_node: Node3D = null
var _torch_light: OmniLight3D = null
var _torch_flame: MeshInstance3D = null
var _torch_enabled: bool = false
var _weapons_sheathed: bool = false
var _in_recovery: bool = false
var _last_foot_clip: String = ""
var _last_foot_phase: float = -1.0

var _current_profile: Dictionary = {}
var _current_weapon_id: String = ""
var _current_offhand_id: String = ""
var _current_state: String = "Idle"
var _return_loco_state: String = "Idle"


func _ready() -> void:
	_rig_container = Node3D.new()
	_rig_container.name = "RigContainer"
	# Quaternius rigs face +Z in glTF; rotate PI so character faces -Z (Godot forward)
	_rig_container.rotation.y = PI
	add_child(_rig_container)


## Rebuilds the complete modular hero from a hero_profile dictionary + weapon/offhand IDs.
func apply_profile(profile: Dictionary, weapon_id: String = "", offhand_id: String = "") -> void:
	_current_profile = profile.duplicate(true)
	_current_weapon_id = weapon_id
	_current_offhand_id = offhand_id
	_current_state = ""
	_return_loco_state = "Idle"

	for child in _rig_container.get_children():
		child.queue_free()
	_skeleton = null
	_anim_player = null
	_right_hand_socket = null
	_left_hand_socket = null
	_back_socket = null
	_head_socket = null
	_right_weapon_node = null
	_left_weapon_node = null
	_torch_node = null
	_torch_light = null
	_torch_flame = null
	_torch_enabled = false
	_weapons_sheathed = false

	var is_female: bool = str(profile.get("body_type", "male")) == "female"
	var skin_tone: String = str(profile.get("skin_tone", "light"))
	var outfit_name: String = str(profile.get("outfit", "ranger"))
	var outfit_variant: int = int(profile.get("outfit_variant", 1))
	var show_hood: bool = bool(profile.get("show_hood", false))
	var show_pauldrons: bool = bool(profile.get("show_pauldrons", true))
	var hairstyle_id: String = str(profile.get("hairstyle", "Hair_SimpleParted"))
	var has_beard: bool = bool(profile.get("has_beard", false))
	var hair_color := Color.html(str(profile.get("hair_color", "#4a3321")))

	# 1. Instantiate Base Character (provides master 65-bone Skeleton3D + Head, Eyes, Eyebrows)
	var base_file: String = "Superhero_Female_FullBody.gltf" if is_female else "Superhero_Male_FullBody.gltf"
	var base_packed: PackedScene = load(BASE_DIR + base_file) as PackedScene
	if base_packed == null:
		push_error("ModularCharacterRig: Missing base character " + base_file)
		return

	var base_root: Node3D = base_packed.instantiate() as Node3D
	base_root.name = "BaseModel"
	_rig_container.add_child(base_root)

	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	_skeleton = anim_hub.call("find_skeleton", base_root) as Skeleton3D if anim_hub != null else null
	if _skeleton == null:
		push_error("ModularCharacterRig: No Skeleton3D found in base model!")
		return

	# Calibrate motion_scale so UAL1/2 root height matches Male/Female pelvis accurately
	var pelvis_idx: int = _skeleton.find_bone("pelvis")
	if pelvis_idx != -1:
		var pelvis_h: float = _skeleton.get_bone_rest(pelvis_idx).origin.length()
		if pelvis_h > 0.1:
			_skeleton.motion_scale = pelvis_h / 0.918

	# Load matching skin texture once so BOTH the base head AND exposed outfit forearms/hands match 100%!
	var skin_tex: Texture2D = _load_skin_texture(is_female, skin_tone)

	# Keep ONLY Head & Neck from the base body mesh (every outfit includes its own full arms & hands!)
	# -> 100% eliminates hand/wrist/forearm skin overlapping on BOTH Male & Female, Peasant & Ranger!
	_prepare_base_meshes(base_root, skin_tex, hair_color)

	# 2. Attach Modular Outfit meshes onto the SAME master Skeleton3D
	var gender_prefix: String = "Female_" if is_female else "Male_"
	var outfit_file: String = gender_prefix + ("Ranger.gltf" if outfit_name == "ranger" else "Peasant.gltf")
	_attach_outfit_meshes(OUTFIT_DIR + outfit_file, outfit_name, outfit_variant, show_hood, show_pauldrons, skin_tex)

	# 3. Create Head, Hand & Back Sockets
	_head_socket = BoneAttachment3D.new()
	_head_socket.name = "HeadSocket"
	_head_socket.bone_name = "Head"
	_skeleton.add_child(_head_socket)

	_right_hand_socket = BoneAttachment3D.new()
	_right_hand_socket.name = "RightHandSocket"
	_right_hand_socket.bone_name = "hand_r"
	_skeleton.add_child(_right_hand_socket)

	_left_hand_socket = BoneAttachment3D.new()
	_left_hand_socket.name = "LeftHandSocket"
	_left_hand_socket.bone_name = "hand_l"
	_skeleton.add_child(_left_hand_socket)

	_back_socket = BoneAttachment3D.new()
	_back_socket.name = "BackSocket"
	_back_socket.bone_name = "spine_03"
	_skeleton.add_child(_back_socket)

	# 4. Attach Hairstyle & Beard cleanly to HeadSocket (exact skull alignment for BOTH Male & Female!)
	var effective_hood: bool = show_hood and outfit_name == "ranger"
	if not effective_hood and hairstyle_id != "None" and not hairstyle_id.is_empty():
		_attach_hair_mesh(HAIR_DIR + hairstyle_id + ".gltf", hair_color, is_female)
	if has_beard and not is_female:
		_attach_hair_mesh(HAIR_DIR + "Hair_Beard.gltf", hair_color, is_female)

	equip_weapons(weapon_id, offhand_id)

	# 5. Build AnimationPlayer with UAL1 + UAL2 library and smooth crossfades
	_setup_animation_player(base_root)


func equip_weapons(weapon_id: String, offhand_id: String = "") -> void:
	_current_weapon_id = weapon_id
	_current_offhand_id = offhand_id
	if _right_weapon_node != null:
		_right_weapon_node.queue_free()
		_right_weapon_node = null
	if _left_weapon_node != null:
		_left_weapon_node.queue_free()
		_left_weapon_node = null

	if _right_hand_socket == null or _left_hand_socket == null:
		return

	var gm: Node = get_node_or_null("/root/GameManager")
	var weapon_catalog: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary if gm != null else {}
	var shield_catalog: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary if gm != null else {}

	# Main weapon (mounted either in hand with edge-aligned slashing grip OR diagonally across the back!)
	if not weapon_id.is_empty() and weapon_catalog.has(weapon_id):
		var wdata: Dictionary = weapon_catalog[weapon_id] as Dictionary
		var wpath: String = str(wdata.get("model", ""))
		var archetype: String = str(wdata.get("archetype", "melee"))
		if ResourceLoader.exists(wpath):
			var packed: PackedScene = load(wpath) as PackedScene
			if packed != null:
				var inst: Node3D = packed.instantiate() as Node3D
				if _weapons_sheathed and _back_socket != null:
					_back_socket.add_child(inst)
					if archetype == "ranged":
						# Bow slung diagonally across upper back
						inst.position = Vector3(0.0, 0.05, -0.17)
						inst.rotation_degrees = Vector3(0.0, 180.0, 38.0)
						inst.scale = Vector3(0.56, 0.56, 0.56)
					else:
						# Sword / Axe / Hammer / Staff sheathed diagonally across upper back
						var bsc: float = 0.54 if archetype == "heavy" else 0.58
						inst.position = Vector3(0.04, 0.04, -0.18)
						inst.rotation_degrees = Vector3(0.0, 0.0, -36.0)
						inst.scale = Vector3(bsc, bsc, bsc)
					_right_weapon_node = inst
				elif archetype == "ranged":
					# Bows held vertically in left hand:
					# Local X (limbs) -> hand_l +Z (vertical), Local +Z (curved belly) -> hand_l +Y (forward past knuckles),
					# Local -Z (bowstring) -> hand_l -Y (cleanly alongside inner forearm!)
					_left_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.08, 0.01)
					inst.basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
					inst.scale = Vector3(0.58, 0.58, 0.58)
					_left_weapon_node = inst
				elif archetype == "magic":
					# Staves & Wands held upright with gem/focus facing forward along hand_r +Y
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.08, 0.02)
					inst.basis = Basis(Vector3.RIGHT, deg_to_rad(82.0)) * Basis(Vector3.UP, deg_to_rad(-90.0))
					inst.scale = Vector3(0.60, 0.60, 0.60)
					_right_weapon_node = inst
				elif archetype == "fist":
					# Fist knuckles / claw gauntlets wrapped cleanly over the right fist:
					# Local -X (knuckle spikes/claws) -> hand_r +Y (thrusting straight forward past knuckles!),
					# Local +Y (top guard) -> hand_r +X (back of hand), Local Z (grip bar) -> hand_r Z (across fingers).
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.095, 0.005)
					inst.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0))
					inst.scale = Vector3(0.66, 0.66, 0.66)
					_right_weapon_node = inst
					# Auto-pair a mirrored gauntlet on the left fist when offhand & torch are free!
					if not _torch_enabled and offhand_id.is_empty():
						var left_fist: Node3D = packed.instantiate() as Node3D
						_left_hand_socket.add_child(left_fist)
						left_fist.position = Vector3(0.0, 0.095, 0.005)
						left_fist.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0))
						left_fist.scale = Vector3(0.66, 0.66, 0.66)
						_enhance_weapon_materials(left_fist, archetype)
						_left_weapon_node = left_fist
				else:
					# Swords, katana, daggers, axes, hammers, spears, halberds:
					# KayKit cutting edges / curved outer katana blade / greataxe & halberd blades live on local -X.
					# RotX(+80) * RotY(-90) sends local +Y (handle->tip) out the thumb (+Z) and local -X (sharp edge)
					# straight forward along hand_r +Y (knuckles = exact leading slash direction!).
					var sc: float = 0.54 if archetype == "heavy" else (0.55 if archetype == "dagger" else 0.58)
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.07, 0.02)
					inst.basis = Basis(Vector3.RIGHT, deg_to_rad(80.0)) * Basis(Vector3.UP, deg_to_rad(-90.0))
					inst.scale = Vector3(sc, sc, sc)
					_right_weapon_node = inst
				_enhance_weapon_materials(inst, archetype)

	# Offhand shield / grimoire / dual-wield dagger
	if _left_weapon_node == null and not offhand_id.is_empty() and shield_catalog.has(offhand_id):
		var sdata: Dictionary = shield_catalog[offhand_id] as Dictionary
		var spath: String = str(sdata.get("model", ""))
		var skind: String = str(sdata.get("kind", "shield"))
		if ResourceLoader.exists(spath):
			var spacked: PackedScene = load(spath) as PackedScene
			if spacked != null:
				if _weapons_sheathed and _back_socket != null:
					if skind == "shield":
						# Shield strapped flat on the back over the weapon!
						var sback: Node3D = spacked.instantiate() as Node3D
						_back_socket.add_child(sback)
						sback.position = Vector3(0.0, 0.05, -0.24)
						sback.rotation_degrees = Vector3(0.0, 180.0, 0.0)
						sback.scale = Vector3(0.58, 0.58, 0.58)
						_enhance_weapon_materials(sback, "shield")
						_left_weapon_node = sback
				elif not _torch_enabled:
					var sinst: Node3D = spacked.instantiate() as Node3D
					_left_hand_socket.add_child(sinst)
					if skind == "book":
						sinst.position = Vector3(0.0, 0.08, 0.04)
						sinst.rotation_degrees = Vector3(0.0, 90.0, 90.0)
						sinst.scale = Vector3(0.85, 0.85, 0.85)
					elif skind == "weapon":
						sinst.position = Vector3(0.0, 0.07, 0.02)
						sinst.basis = Basis(Vector3.RIGHT, deg_to_rad(80.0)) * Basis(Vector3.UP, deg_to_rad(-90.0))
						sinst.scale = Vector3(0.55, 0.55, 0.55)
					else:
						# Forearm-strapped shield on outer back of left hand (hand_l -X = straight forward during Block!):
						# Local +Y (top) -> hand_l +Z (up), Local +Z (front face/boss) -> hand_l -X (outward from forearm).
						# Positioned outside the hand so fingers grip the back strap and NEVER clip through the front boss!
						sinst.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0))
						if offhand_id == "shield_wood":
							sinst.position = Vector3(-0.055, 0.04, 0.0)
							sinst.scale = Vector3(0.78, 0.78, 0.78)
						else:
							sinst.position = Vector3(-0.115, 0.04, 0.0)
							sinst.scale = Vector3(0.62, 0.62, 0.62)
					_enhance_weapon_materials(sinst, skind)
					_left_weapon_node = sinst

	refresh_idle_stance(0.22)


## Moves weapons cleanly between hands and the BackSocket (spine_03).
func set_weapons_sheathed(sheathed: bool) -> void:
	if _weapons_sheathed == sheathed:
		return
	_weapons_sheathed = sheathed
	equip_weapons(_current_weapon_id, _current_offhand_id)


func is_weapons_sheathed() -> bool:
	return _weapons_sheathed


func is_torch_enabled() -> bool:
	return _torch_enabled


## Returns true when the character is actively holding a shield in their left hand.
func has_shield_equipped() -> bool:
	if _weapons_sheathed or _torch_enabled or _current_offhand_id.is_empty():
		return false
	var gm: Node = get_node_or_null("/root/GameManager")
	var shield_catalog: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary if gm != null else {}
	if not shield_catalog.has(_current_offhand_id):
		return false
	var sdata: Dictionary = shield_catalog[_current_offhand_id] as Dictionary
	return str(sdata.get("kind", "shield")) == "shield"


## Returns true when the character has an off-hand Spellbook / Grimoire equipped (works even with Torch lit!).
func has_book_equipped() -> bool:
	if _weapons_sheathed or _current_offhand_id.is_empty():
		return false
	var gm: Node = get_node_or_null("/root/GameManager")
	var shield_catalog: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary if gm != null else {}
	if not shield_catalog.has(_current_offhand_id):
		return false
	var sdata: Dictionary = shield_catalog[_current_offhand_id] as Dictionary
	return str(sdata.get("kind", "")) == "book"


## Toggles a dedicated, stylized Hand-Held Explorer's Torch in the left hand
## (carved wooden shaft, leather grip, iron brazier cup, animated layered flame, embers & warm light).
func toggle_torch() -> bool:
	_torch_enabled = not _torch_enabled
	if _torch_node != null:
		_torch_node.queue_free()
		_torch_node = null
		_torch_light = null
		_torch_flame = null
	if _torch_enabled and _left_hand_socket != null:
		if _left_weapon_node != null and not _weapons_sheathed:
			_left_weapon_node.visible = false
		_torch_node = _build_handheld_torch()
		_left_hand_socket.add_child(_torch_node)
		# Held upright out of the left fist cleanly (matching sword grip angle)
		_torch_node.position = Vector3(0.0, 0.06, 0.02)
		_torch_node.basis = Basis(Vector3.RIGHT, deg_to_rad(82.0))
	else:
		if _left_weapon_node != null and not _weapons_sheathed:
			_left_weapon_node.visible = true
		elif not _weapons_sheathed and not _current_offhand_id.is_empty():
			equip_weapons(_current_weapon_id, _current_offhand_id)
	refresh_idle_stance(0.20)
	return _torch_enabled


func _build_handheld_torch() -> Node3D:
	var root := Node3D.new()
	root.name = "HandheldTorch"

	# 1. Tapered Wooden Shaft
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.38, 0.23, 0.12)
	wood_mat.roughness = 0.84
	wood_mat.rim_enabled = true
	wood_mat.rim = 0.18
	var shaft := MeshInstance3D.new()
	var shaft_cyl := CylinderMesh.new()
	shaft_cyl.top_radius = 0.036
	shaft_cyl.bottom_radius = 0.022
	shaft_cyl.height = 0.54
	shaft_cyl.radial_segments = 12
	shaft_cyl.material = wood_mat
	shaft.mesh = shaft_cyl
	shaft.position = Vector3(0.0, 0.14, 0.0)
	root.add_child(shaft)

	# 2. Dark Leather Grip Band around the handle
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.20, 0.12, 0.08)
	grip_mat.roughness = 0.90
	var grip := MeshInstance3D.new()
	var grip_cyl := CylinderMesh.new()
	grip_cyl.top_radius = 0.032
	grip_cyl.bottom_radius = 0.030
	grip_cyl.height = 0.15
	grip_cyl.radial_segments = 12
	grip_cyl.material = grip_mat
	grip.mesh = grip_cyl
	grip.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(grip)

	# 3. Forged Iron Brazier Collar & Cup at top
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.26, 0.29, 0.34)
	iron_mat.metallic = 0.82
	iron_mat.roughness = 0.32
	iron_mat.rim_enabled = true
	iron_mat.rim = 0.30
	var cup := MeshInstance3D.new()
	var cup_cyl := CylinderMesh.new()
	cup_cyl.top_radius = 0.072
	cup_cyl.bottom_radius = 0.038
	cup_cyl.height = 0.11
	cup_cyl.radial_segments = 12
	cup_cyl.material = iron_mat
	cup.mesh = cup_cyl
	cup.position = Vector3(0.0, 0.43, 0.0)
	root.add_child(cup)

	# 4. Glowing Charcoal / Oil Pitch Top
	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(0.25, 0.09, 0.04)
	coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.34, 0.05)
	coal_mat.emission_energy_multiplier = 2.6
	var coal := MeshInstance3D.new()
	var coal_sph := SphereMesh.new()
	coal_sph.radius = 0.058
	coal_sph.height = 0.09
	coal_sph.radial_segments = 12
	coal_sph.rings = 6
	coal_sph.material = coal_mat
	coal.mesh = coal_sph
	coal.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(coal)

	# 5. Stylized Animated Flame Cone (bright HDR so Bloom creates a soft fire halo!)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.82, 0.28)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.58, 0.14)
	flame_mat.emission_energy_multiplier = 5.4
	_torch_flame = MeshInstance3D.new()
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.004
	flame_mesh.bottom_radius = 0.056
	flame_mesh.height = 0.18
	flame_mesh.radial_segments = 10
	flame_mesh.material = flame_mat
	_torch_flame.mesh = flame_mesh
	_torch_flame.position = Vector3(0.0, 0.57, 0.0)
	root.add_child(_torch_flame)

	# 6. Rising Fire Ember Particles
	var embers := GPUParticles3D.new()
	embers.amount = 14
	embers.lifetime = 0.9
	embers.position = Vector3(0.0, 0.54, 0.0)
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.045
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 22.0
	proc.initial_velocity_min = 0.35
	proc.initial_velocity_max = 0.75
	proc.gravity = Vector3(0.0, 0.35, 0.0)
	proc.scale_min = 0.45
	proc.scale_max = 1.0
	embers.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = Color(1.0, 0.65, 0.18)
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 0.55, 0.10)
	qmat.emission_energy_multiplier = 3.5
	quad.material = qmat
	embers.draw_pass_1 = quad
	root.add_child(embers)

	# 7. Warm Flickering Torch Light
	_torch_light = OmniLight3D.new()
	_torch_light.position = Vector3(0.0, 0.62, 0.0)
	_torch_light.light_color = Color(1.0, 0.68, 0.28)
	_torch_light.light_energy = 2.6
	_torch_light.omni_range = 14.0
	_torch_light.shadow_enabled = false
	root.add_child(_torch_light)

	return root


func set_animation_paused(paused: bool) -> void:
	if _anim_player != null:
		_anim_player.active = not paused
	if _torch_light != null:
		_torch_light.visible = (not paused) and _torch_enabled
	set_process(not paused)


func _process(_delta: float) -> void:
	if _torch_light != null and _torch_light.visible:
		var t: float = float(Time.get_ticks_msec()) * 0.009
		var flick: float = sin(t) * 0.24 + sin(t * 2.3) * 0.12
		_torch_light.light_energy = 2.45 + flick
		if _torch_flame != null:
			_torch_flame.scale = Vector3(1.0 + flick * 0.22, 1.0 + flick * 0.45, 1.0 + flick * 0.22)

	# Animation-phase locked footstep detection (only evaluated when something listens, i.e. the Player!)
	if not footstep_planted.has_connections():
		return
	if _anim_player != null and _anim_player.is_playing():
		if _current_state == "Walk" or _current_state == "Block_Walk" or _current_state == "Jog" or _current_state == "Sprint":
			var cur_clip: String = String(_anim_player.current_animation)
			var dur: float = _anim_player.current_animation_length
			if dur > 0.05:
				var phase: float = fposmod(_anim_player.current_animation_position / dur, 1.0)
				if cur_clip != _last_foot_clip or _last_foot_phase < 0.0:
					_last_foot_clip = cur_clip
					_last_foot_phase = phase
				else:
					var left_p: float = 0.01
					var right_p: float = 0.51
					var intensity: float = 0.48
					if _current_state == "Jog":
						left_p = 0.03
						right_p = 0.54
						intensity = 0.78
					elif _current_state == "Sprint":
						left_p = 0.02
						right_p = 0.56
						intensity = 1.0
					if _phase_crossed(_last_foot_phase, phase, left_p):
						footstep_planted.emit(true, intensity)
					if _phase_crossed(_last_foot_phase, phase, right_p):
						footstep_planted.emit(false, intensity)
					_last_foot_phase = phase
		else:
			_last_foot_clip = ""
			_last_foot_phase = -1.0
	else:
		_last_foot_clip = ""
		_last_foot_phase = -1.0


func _phase_crossed(prev_p: float, cur_p: float, target: float) -> bool:
	if cur_p >= prev_p:
		return prev_p < target and cur_p >= target
	return target > prev_p or target <= cur_p


## Smoothly switches between Idle, Walk, Jog, and Sprint based on 0..1 speed.
func set_locomotion_speed(normalized_speed: float) -> void:
	var target_state: String = "Idle"
	if normalized_speed >= 0.85:
		target_state = "Sprint"
	elif normalized_speed >= 0.55:
		target_state = "Jog"
	elif normalized_speed >= 0.15:
		target_state = "Walk"
	_return_loco_state = target_state
	# While standing still, let any active one-shot action or UAL2 follow-through recovery
	# finish gracefully into Idle via _on_animation_finished; moving interrupts seamlessly!
	if target_state == "Idle" and _anim_player != null and _anim_player.is_playing():
		if _in_recovery or not LOOPING_STATES.has(_current_state):
			return
	var blend_t: float = 0.20 if target_state == "Idle" else 0.14
	travel(target_state, blend_t)


func refresh_idle_stance(blend: float = 0.22) -> void:
	if _anim_player == null:
		return
	if _current_state == "Idle" or _in_recovery:
		_in_recovery = false
		travel("Idle", blend)


func get_equipped_archetype() -> String:
	var gm: Node = get_node_or_null("/root/GameManager")
	var wcat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary if gm != null else {}
	if not _current_weapon_id.is_empty() and wcat.has(_current_weapon_id):
		var wdata: Dictionary = wcat[_current_weapon_id] as Dictionary
		return str(wdata.get("archetype", "melee"))
	return "melee"


func get_equipped_style() -> String:
	var gm: Node = get_node_or_null("/root/GameManager")
	var wcat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary if gm != null else {}
	if not _current_weapon_id.is_empty() and wcat.has(_current_weapon_id):
		var wdata: Dictionary = wcat[_current_weapon_id] as Dictionary
		return str(wdata.get("style", wdata.get("archetype", "sword")))
	return "sword"


func _resolve_clip(state_name: String) -> String:
	if _anim_player == null:
		return ""
	var effective_state: String = state_name
	var arch: String = get_equipped_archetype()
	var style: String = get_equipped_style()

	if state_name == "Idle":
		if _torch_enabled:
			effective_state = "Idle_Torch"
		elif _weapons_sheathed:
			effective_state = "Idle_Relaxed"
		elif arch == "magic":
			effective_state = "Idle_Magic"
		elif arch == "ranged":
			effective_state = "Idle_Bow"
		else:
			effective_state = "Idle_Sword"
	elif state_name == "Block":
		effective_state = "Block_Shield" if has_shield_equipped() else "Block_Sword"
	elif state_name == "Block_Walk":
		effective_state = "Block_Shield_Walk" if has_shield_equipped() else "Block_Sword_Walk"
	elif state_name == "Parry_Deflect":
		effective_state = "Parry_Shield" if has_shield_equipped() else "Parry_Sword"
	elif state_name == "Attack_A":
		if style == "bow":
			effective_state = "Bow_Shoot"
		elif arch == "magic" or style.begins_with("staff") or style.begins_with("wand"):
			effective_state = "Spell_Light"
		elif style == "fist" or style == "claw":
			effective_state = "Fist_A"
		elif style == "axe":
			effective_state = "Axe_Chop"
		elif style == "hammer" or style == "greatsword":
			effective_state = "Heavy_A"
		elif style == "spear":
			effective_state = "Polearm_Thrust"
		elif style == "halberd":
			effective_state = "Polearm_Sweep"
		elif style == "dagger":
			effective_state = "Dagger_A"
	elif state_name == "Attack_Heavy":
		if style == "bow":
			effective_state = "Bow_Heavy"
		elif arch == "magic" or style.begins_with("staff") or style.begins_with("wand"):
			effective_state = "Spell_Heavy"
		elif style == "claw":
			effective_state = "Claw_Rip"
		elif style == "fist":
			effective_state = "Fist_Heavy"
		elif style == "axe" or style == "hammer" or style == "greatsword" or style == "halberd":
			effective_state = "Heavy_Smash"
		elif style == "spear":
			effective_state = "Polearm_Thrust"
		elif style == "dagger":
			effective_state = "Dagger_Heavy"
		else:
			effective_state = "Sword_Dash"
	if not STATE_CLIP_CANDIDATES.has(effective_state):
		return ""
	var candidates: Array = STATE_CLIP_CANDIDATES[effective_state] as Array
	for c in candidates:
		var cname: String = str(c)
		if _anim_player.has_animation(cname):
			return cname
		# Also try Godot's auto-stripped form (without _Loop) automatically
		if cname.ends_with("_Loop"):
			var stripped: String = cname.trim_suffix("_Loop")
			if _anim_player.has_animation(stripped):
				return stripped
	return ""


## Smoothly crossfades to any named state (no-op if already playing that exact resolved clip).
func travel(state_name: String, blend: float = 0.16, speed: float = 1.0) -> void:
	var clip: String = _resolve_clip(state_name)
	if clip.is_empty():
		push_warning("ModularCharacterRig: Missing animation for state " + state_name)
		return
	if _current_state == state_name and _anim_player.is_playing() and _anim_player.current_animation == clip:
		if not is_equal_approx(_anim_player.speed_scale, speed):
			_anim_player.speed_scale = speed
		return
	_in_recovery = false
	_current_state = state_name
	_anim_player.play(clip, blend, speed)


## Seamless pose-blended action trigger (combos, roll, cast, block, preview buttons).
## Never calls stop() so Godot preserves the live skeleton crossfade buffer on every transition!
func play_action(state_name: String, blend: float = 0.09, speed: float = 1.0) -> void:
	var clip: String = _resolve_clip(state_name)
	if clip.is_empty():
		push_warning("ModularCharacterRig: Missing animation for state " + state_name)
		return
	var target_clip: String = clip
	if _anim_player.is_playing() and _anim_player.current_animation == clip:
		var alt_clip: String = clip + "_Alt"
		if _anim_player.has_animation(alt_clip):
			target_clip = alt_clip
		else:
			_anim_player.seek(0.0, true)
	_in_recovery = false
	_current_state = state_name
	_anim_player.play(target_clip, blend, speed)


func get_active_state() -> String:
	return _current_state


func get_right_hand_world_pos() -> Vector3:
	if _right_hand_socket != null and is_instance_valid(_right_hand_socket):
		return _right_hand_socket.global_position
	return global_position + Vector3(0.0, 1.25, 0.0)


func get_left_hand_world_pos() -> Vector3:
	if _left_hand_socket != null and is_instance_valid(_left_hand_socket):
		return _left_hand_socket.global_position
	return global_position + Vector3(0.0, 1.25, 0.0)


func _on_animation_finished(_anim_name: StringName) -> void:
	if _current_state == "Death" or LOOPING_STATES.has(_current_state):
		return
	# When stopping mid-combo while standing still, flow seamlessly through the matching UAL2 recovery clip!
	if _return_loco_state == "Idle" and not _in_recovery and RECOVERY_CHAIN.has(_current_state):
		var rec_state: String = str(RECOVERY_CHAIN[_current_state])
		var rec_clip: String = _resolve_clip(rec_state)
		if not rec_clip.is_empty():
			_in_recovery = true
			_current_state = rec_state
			_anim_player.play(rec_clip, 0.08, 1.15)
			return
	_in_recovery = false
	travel(_return_loco_state, 0.20)


func _load_skin_texture(is_female: bool, skin_tone: String) -> Texture2D:
	var skin_file: String = ""
	if is_female:
		skin_file = "T_Superhero_Female_Light_BaseColor.png" if skin_tone == "light" else "T_Superhero_Female_Dark_BaseColor.png"
	else:
		skin_file = "T_Superhero_Male_Ligh.png" if skin_tone == "light" else "T_Superhero_Male_Dark.png"
	return load(BASE_DIR + skin_file) as Texture2D if ResourceLoader.exists(BASE_DIR + skin_file) else null


func _prepare_base_meshes(base_root: Node, skin_tex: Texture2D, hair_color: Color) -> void:
	# Strict Head & Neck whitelist ONLY (every outfit already includes its own complete arms & hands!)
	var allowed_bones: Dictionary = {}
	var head_bones: PackedStringArray = PackedStringArray(["Head", "neck_01"])
	for bname in head_bones:
		var idx: int = _skeleton.find_bone(bname)
		if idx != -1:
			allowed_bones[idx] = true

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(base_root, meshes)
	for mi in meshes:
		var lower_name: String = mi.name.to_lower()
		if lower_name.contains("eyebrow"):
			_tint_all_surfaces(mi, hair_color)
			_enhance_character_mesh_hd(mi, "hair", null)
		elif lower_name.contains("eye"):
			_enhance_character_mesh_hd(mi, "eye", null)
		else:
			if mi.mesh != null:
				var filtered: ArrayMesh = _build_bone_filtered_mesh(mi.mesh, allowed_bones)
				if filtered.get_surface_count() > 0:
					mi.mesh = filtered
			if skin_tex != null:
				_replace_albedo_texture(mi, skin_tex)
			_enhance_character_mesh_hd(mi, "skin", null)


func _build_bone_filtered_mesh(src_mesh: Mesh, allowed_bones: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src_mesh.get_surface_count():
		var arrays: Array = src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		var bones: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or indices.is_empty() or bones == null or weights == null:
			continue

		var bones_arr: PackedInt32Array = PackedInt32Array(bones)
		var weights_arr: PackedFloat32Array = PackedFloat32Array(weights)
		var bones_per_vert: int = int(bones_arr.size() / maxi(1, verts.size()))
		if bones_per_vert != 4 and bones_per_vert != 8:
			bones_per_vert = 4

		var vert_allowed := PackedByteArray()
		vert_allowed.resize(verts.size())
		for vi in verts.size():
			var allowed_w: float = 0.0
			var base_off: int = vi * bones_per_vert
			for k in bones_per_vert:
				var w: float = weights_arr[base_off + k]
				if w > 0.001 and allowed_bones.has(bones_arr[base_off + k]):
					allowed_w += w
			vert_allowed[vi] = 1 if allowed_w >= 0.45 else 0

		var kept_indices := PackedInt32Array()
		var i: int = 0
		while i + 2 < indices.size():
			var ia: int = indices[i]
			var ib: int = indices[i + 1]
			var ic: int = indices[i + 2]
			if vert_allowed[ia] == 1 and vert_allowed[ib] == 1 and vert_allowed[ic] == 1:
				kept_indices.append(ia)
				kept_indices.append(ib)
				kept_indices.append(ic)
			i += 3

		if kept_indices.is_empty():
			continue

		var clean_arrays: Array = []
		clean_arrays.resize(Mesh.ARRAY_MAX)
		clean_arrays[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
		clean_arrays[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		clean_arrays[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		clean_arrays[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
		clean_arrays[Mesh.ARRAY_BONES] = arrays[Mesh.ARRAY_BONES]
		clean_arrays[Mesh.ARRAY_WEIGHTS] = arrays[Mesh.ARRAY_WEIGHTS]
		clean_arrays[Mesh.ARRAY_INDEX] = kept_indices

		var flags: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones_per_vert == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean_arrays, [], {}, flags)
		var mat: Material = src_mesh.surface_get_material(s)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


func _attach_outfit_meshes(gltf_path: String, outfit_name: String, variant: int, show_hood: bool, show_pauldrons: bool, skin_tex: Texture2D) -> void:
	if not ResourceLoader.exists(gltf_path):
		push_warning("ModularCharacterRig: Missing outfit " + gltf_path)
		return
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return
	var temp_inst: Node = packed.instantiate()

	var alt_tex_path: String = ""
	var orm_tex_path: String = ""
	if outfit_name == "peasant":
		alt_tex_path = OUTFIT_DIR + ("T_Peasant_2_BaseColor.png" if variant == 2 else "T_Peasant_BaseColor.png")
		orm_tex_path = OUTFIT_DIR + "T_Peasant_ORM.png"
	else:
		alt_tex_path = OUTFIT_DIR + ("T_Ranger_3_BaseColor.png" if variant == 2 else "T_Ranger_BaseColor.png")
		orm_tex_path = OUTFIT_DIR + "T_Ranger_ORM.png"
	var outfit_tex: Texture2D = load(alt_tex_path) as Texture2D if ResourceLoader.exists(alt_tex_path) else null
	var orm_tex: Texture2D = load(orm_tex_path) as Texture2D if ResourceLoader.exists(orm_tex_path) else null

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(temp_inst, meshes)
	for mi in meshes:
		var mname: String = mi.name.to_lower()
		if mname.contains("hood") and not show_hood:
			continue
		if mname.contains("pauldron") and not show_pauldrons:
			continue
		mi.get_parent().remove_child(mi)
		_skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		# Per-surface assignment: preserve exposed hand/forearm SKIN surfaces (MI_Regular_Male/Female)
		# with the hero's exact skin tone instead of painting them with clothing fabric!
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if not (mat is StandardMaterial3D):
				continue
			var smat: StandardMaterial3D = mat as StandardMaterial3D
			var mat_lower: String = smat.resource_name.to_lower()
			var tex_lower: String = smat.albedo_texture.resource_path.to_lower() if smat.albedo_texture != null else ""
			var is_skin_surf: bool = (
				mat_lower.contains("regular")
				or mat_lower.contains("superhero")
				or mat_lower.contains("skin")
				or tex_lower.contains("regular")
				or tex_lower.contains("superhero")
			)
			if is_skin_surf:
				if skin_tex != null:
					_replace_surface_albedo(mi, surf, skin_tex)
				_enhance_character_surface_hd(mi, surf, "skin", null)
			else:
				if outfit_tex != null:
					_replace_surface_albedo(mi, surf, outfit_tex)
				_enhance_character_surface_hd(mi, surf, "cloth", orm_tex)

	temp_inst.free()


func _attach_hair_mesh(gltf_path: String, tint: Color, is_female: bool) -> void:
	if not ResourceLoader.exists(gltf_path) or _head_socket == null:
		return
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return
	var temp_inst: Node = packed.instantiate()
	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	var hair_skel: Skeleton3D = anim_hub.call("find_skeleton", temp_inst) as Skeleton3D if anim_hub != null else null

	# Read the hairstyle's native Head rest transform so we remove all cross-gender IBM mismatch!
	var hair_head_rest := Transform3D.IDENTITY
	var native_female: bool = is_female
	if hair_skel != null:
		var h_idx: int = hair_skel.find_bone("Head")
		if h_idx != -1:
			hair_head_rest = hair_skel.get_bone_global_rest(h_idx)
			# Male-exported hairs have Head Y ~ 1.600m; Female-exported hairs have Head Y ~ 1.550m
			native_female = hair_head_rest.origin.y <= 1.575

	# Mount hair rigidly on HeadSocket with exact Male/Female skull alignment
	var hair_pivot := Node3D.new()
	hair_pivot.name = "HairPivot"
	if is_female and not native_female:
		# Male-sculpted hair (e.g. SimpleParted, Buzzed) on Female skull:
		# Female crown is +6.7mm higher and skull center is -11.6mm further back relative to Head bone
		hair_pivot.position = Vector3(0.0, 0.006, -0.011)
		hair_pivot.scale = Vector3(1.0, 1.015, 1.04)
	elif not is_female and native_female:
		# Female-sculpted hair (e.g. Long, Buns, Pixie) on Male skull:
		# Male crown is -6.7mm lower, temples slightly wider, and skull center +11.6mm further forward
		hair_pivot.position = Vector3(0.0, -0.006, 0.011)
		hair_pivot.scale = Vector3(1.025, 1.0, 1.0)
	_head_socket.add_child(hair_pivot)

	var inv_head: Transform3D = hair_head_rest.affine_inverse()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(temp_inst, meshes)
	for mi in meshes:
		mi.get_parent().remove_child(mi)
		mi.skin = null
		mi.skeleton = NodePath("")
		mi.transform = inv_head
		hair_pivot.add_child(mi)
		_tint_all_surfaces(mi, tint)
		_enhance_character_mesh_hd(mi, "hair", null)
	temp_inst.free()


func _setup_animation_player(base_root: Node) -> void:
	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	if anim_hub == null:
		return
	_anim_player = anim_hub.call("find_animation_player", base_root) as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "HeroAnimPlayer"
		base_root.add_child(_anim_player)

	_anim_player.root_node = _anim_player.get_path_to(base_root)
	_anim_player.playback_default_blend_time = 0.14
	var lib: AnimationLibrary = anim_hub.call("create_retargeted_library", _skeleton, base_root) as AnimationLibrary
	if _anim_player.has_animation_library("ual"):
		_anim_player.remove_animation_library("ual")
	_anim_player.add_animation_library("ual", lib)

	if not _anim_player.animation_finished.is_connected(_on_animation_finished):
		_anim_player.animation_finished.connect(_on_animation_finished)

	travel("Idle", 0.0)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


func _replace_albedo_texture(mi: MeshInstance3D, tex: Texture2D) -> void:
	for surf in mi.get_surface_override_material_count():
		_replace_surface_albedo(mi, surf, tex)


func _replace_surface_albedo(mi: MeshInstance3D, surf: int, tex: Texture2D) -> void:
	var mat: Material = mi.get_active_material(surf)
	if mat is StandardMaterial3D:
		var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		dup.albedo_texture = tex
		mi.set_surface_override_material(surf, dup)


func _tint_all_surfaces(mi: MeshInstance3D, color: Color) -> void:
	for surf in mi.get_surface_override_material_count():
		var mat: Material = mi.get_active_material(surf)
		if mat is StandardMaterial3D:
			var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.albedo_color = color
			mi.set_surface_override_material(surf, dup)


static func _get_cloth_detail_normal() -> Texture2D:
	if _cached_cloth_detail_normal == null:
		var n := FastNoiseLite.new()
		n.seed = 4096
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.28
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		var nt := NoiseTexture2D.new()
		nt.width = 512
		nt.height = 512
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 3.2
		nt.noise = n
		_cached_cloth_detail_normal = nt
	return _cached_cloth_detail_normal


static func _get_detail_weight_tex() -> Texture2D:
	if _cached_detail_weight_tex == null:
		# Pure white RGB with 0.28 alpha so BLEND_MODE_MUL keeps albedo 100% untouched
		# while gently layering 28% fine cloth/leather weave onto the 4K sculpted outfit normal map!
		var img: Image = Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 1.0, 1.0, 0.28))
		_cached_detail_weight_tex = ImageTexture.create_from_image(img)
	return _cached_detail_weight_tex


static func _get_weapon_hd_shader() -> Shader:
	if _cached_weapon_shader == null and ResourceLoader.exists(WEAPON_HD_SHADER_PATH):
		_cached_weapon_shader = load(WEAPON_HD_SHADER_PATH) as Shader
	return _cached_weapon_shader


## Boosts character/outfit/hair/eye PBR crispness to full 4K HD:
## 16x anisotropic filtering, 4K ORM baked ambient occlusion, stronger sculpted normals,
## fine cloth/leather micro-weave detail normal, glossy eye catchlights, and stylized rim highlights!
func _enhance_character_mesh_hd(mi: MeshInstance3D, surface_kind: String, orm_tex: Texture2D) -> void:
	for surf in mi.get_surface_override_material_count():
		_enhance_character_surface_hd(mi, surf, surface_kind, orm_tex)


func _enhance_character_surface_hd(mi: MeshInstance3D, surf: int, surface_kind: String, orm_tex: Texture2D) -> void:
	var mat: Material = mi.get_active_material(surf)
	if not (mat is StandardMaterial3D):
		return
	var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	if surface_kind == "eye":
		dup.roughness = 0.14
		dup.metallic_specular = 0.85
		dup.clearcoat_enabled = true
		dup.clearcoat = 0.65
		dup.clearcoat_roughness = 0.10
		dup.rim_enabled = true
		dup.rim = 0.22
		dup.rim_tint = 0.25
	elif surface_kind == "hair":
		if dup.normal_enabled:
			dup.normal_scale = 1.35
		dup.roughness = 0.46
		dup.anisotropy_enabled = true
		dup.anisotropy = 0.45
		dup.rim_enabled = true
		dup.rim = 0.30
		dup.rim_tint = 0.40
	elif surface_kind == "skin":
		if dup.normal_enabled:
			dup.normal_scale = 1.20
		dup.roughness = 0.60
		dup.metallic = 0.0
		dup.metallic_specular = 0.42
		dup.rim_enabled = true
		dup.rim = 0.22
		dup.rim_tint = 0.65
	else:
		# 4K Cloth / Leather / Armor outfit surfaces
		if dup.normal_enabled:
			dup.normal_scale = 1.48
		if orm_tex != null:
			dup.ao_enabled = true
			dup.ao_texture = orm_tex
			dup.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			dup.ao_light_affect = 0.36
		dup.detail_enabled = true
		dup.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		dup.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		dup.detail_albedo = _get_detail_weight_tex()
		dup.detail_normal = _get_cloth_detail_normal()
		dup.rim_enabled = true
		dup.rim = 0.26
		dup.rim_tint = 0.42

	mi.set_surface_override_material(surf, dup)


## Upgrades KayKit weapons & shields with our custom HD forged-steel / wood-grain / glowing-gem PBR shader,
## and upgrades textured offhand props (like the Arcanist Grimoire) with 16x anisotropic crisp PBR!
func _enhance_weapon_materials(root: Node, archetype: String) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var weapon_shader: Shader = _get_weapon_hd_shader()
	var is_metal_heavy: bool = archetype == "melee" or archetype == "heavy" or archetype == "weapon" or archetype == "shield"
	var metal_boost: float = 1.0 if is_metal_heavy else (0.85 if archetype == "magic" else 0.65)
	var gem_glow: float = 1.75 if archetype == "magic" else 1.15

	for mi in meshes:
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if not (mat is StandardMaterial3D):
				continue
			var smat: StandardMaterial3D = mat as StandardMaterial3D
			var tex_path: String = smat.albedo_texture.resource_path.to_lower() if smat.albedo_texture != null else ""
			var is_kaykit_weapon: bool = tex_path.contains("weapons_bits") or smat.resource_name.to_lower() == "weapons"

			if is_kaykit_weapon and weapon_shader != null and smat.albedo_texture != null:
				var sh_mat := ShaderMaterial.new()
				sh_mat.shader = weapon_shader
				sh_mat.set_shader_parameter("albedo_tex", smat.albedo_texture)
				sh_mat.set_shader_parameter("metal_boost", metal_boost)
				sh_mat.set_shader_parameter("micro_detail_strength", 0.58)
				sh_mat.set_shader_parameter("rim_strength", 0.36)
				sh_mat.set_shader_parameter("gem_emission_strength", gem_glow)
				mi.set_surface_override_material(surf, sh_mat)
			else:
				# Textured Fantasy Props (Grimoire / Spellbook / custom offhands)
				var dup: StandardMaterial3D = smat.duplicate() as StandardMaterial3D
				dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if dup.normal_enabled:
					dup.normal_scale = 1.35
				dup.metallic = 0.28 if is_metal_heavy else 0.16
				dup.roughness = 0.36 if is_metal_heavy else 0.46
				dup.metallic_specular = 0.68
				dup.rim_enabled = true
				dup.rim = 0.32
				dup.rim_tint = 0.38
				mi.set_surface_override_material(surf, dup)
