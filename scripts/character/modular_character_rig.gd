class_name ModularCharacterRig
extends Node3D
## Unified 65-bone Quaternius Character Rig supporting:
## - Male / Female base head, eyes, eyebrows, and hands (bone-weight filtered so outfits NEVER clip)
## - Light / Dark skin textures
## - Modular Peasant / Ranger outfits with 2 color variants + Hood & Pauldrons toggles
## - Rigged-to-Head-Bone Hairstyles + Beard with custom hair color tint
## - Properly scaled & oriented Right-hand (hand_r) and Left-hand (hand_l) KayKit weapon & shield sockets
## - Verified AnimationTree StateMachine (Idle, Walk, Jog, Sprint, Block, Jump, Roll, 3-Hit Combo, Heavy, Cast)

const BASE_DIR := "res://assets/models/characters/base/"
const OUTFIT_DIR := "res://assets/models/characters/outfits/"
const HAIR_DIR := "res://assets/models/characters/hairstyles/"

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

var _rig_container: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _state_playback: AnimationNodeStateMachinePlayback = null

var _right_hand_socket: BoneAttachment3D = null
var _left_hand_socket: BoneAttachment3D = null
var _right_weapon_node: Node3D = null
var _left_weapon_node: Node3D = null

var _current_profile: Dictionary = {}
var _current_weapon_id: String = ""
var _current_offhand_id: String = ""
var _current_loco_state: String = "Idle"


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
	_current_loco_state = "Idle"

	for child in _rig_container.get_children():
		child.queue_free()
	_skeleton = null
	_anim_player = null
	_anim_tree = null
	_state_playback = null
	_right_hand_socket = null
	_left_hand_socket = null
	_right_weapon_node = null
	_left_weapon_node = null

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

	# Keep ONLY Head/Neck (and bare Hands for Peasant) using exact bone weights -> zero skin overlap!
	_prepare_base_meshes(base_root, is_female, skin_tone, outfit_name, hair_color)

	# 2. Attach Modular Outfit meshes onto the SAME master Skeleton3D
	var gender_prefix: String = "Female_" if is_female else "Male_"
	var outfit_file: String = gender_prefix + ("Ranger.gltf" if outfit_name == "ranger" else "Peasant.gltf")
	_attach_outfit_meshes(OUTFIT_DIR + outfit_file, outfit_name, outfit_variant, show_hood, show_pauldrons)

	# 3. Attach Rigged Hairstyle & Beard onto the SAME master Skeleton3D
	var effective_hood: bool = show_hood and outfit_name == "ranger"
	if not effective_hood and hairstyle_id != "None" and not hairstyle_id.is_empty():
		_attach_hair_mesh(HAIR_DIR + hairstyle_id + ".gltf", hair_color)
	if has_beard and not is_female:
		_attach_hair_mesh(HAIR_DIR + "Hair_Beard.gltf", hair_color)

	# 4. Create Hand Weapon/Shield Sockets
	_right_hand_socket = BoneAttachment3D.new()
	_right_hand_socket.name = "RightHandSocket"
	_right_hand_socket.bone_name = "hand_r"
	_skeleton.add_child(_right_hand_socket)

	_left_hand_socket = BoneAttachment3D.new()
	_left_hand_socket.name = "LeftHandSocket"
	_left_hand_socket.bone_name = "hand_l"
	_skeleton.add_child(_left_hand_socket)

	equip_weapons(weapon_id, offhand_id)

	# 5. Build AnimationPlayer + AnimationTree StateMachine
	_setup_animation_tree(base_root)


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

	# Main weapon (scaled to realistic Quaternius hand proportion & oriented blade-forward/upward)
	if not weapon_id.is_empty() and weapon_catalog.has(weapon_id):
		var wdata: Dictionary = weapon_catalog[weapon_id] as Dictionary
		var wpath: String = str(wdata.get("model", ""))
		var archetype: String = str(wdata.get("archetype", "melee"))
		if ResourceLoader.exists(wpath):
			var packed: PackedScene = load(wpath) as PackedScene
			if packed != null:
				var inst: Node3D = packed.instantiate() as Node3D
				if archetype == "ranged":
					# Bows are held vertically in the left hand
					_left_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.08, 0.02)
					inst.rotation_degrees = Vector3(0.0, 0.0, 90.0)
					inst.scale = Vector3(0.58, 0.58, 0.58)
					_left_weapon_node = inst
				elif archetype == "magic":
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.09, 0.02)
					inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					inst.scale = Vector3(0.60, 0.60, 0.60)
					_right_weapon_node = inst
				else:
					# Swords, axes, hammers, daggers, halberd in right hand
					var sc: float = 0.54 if archetype == "heavy" else 0.58
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.08, 0.02)
					inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					inst.scale = Vector3(sc, sc, sc)
					_right_weapon_node = inst

	# Offhand shield (when not holding a bow)
	if _left_weapon_node == null and not offhand_id.is_empty() and shield_catalog.has(offhand_id):
		var sdata: Dictionary = shield_catalog[offhand_id] as Dictionary
		var spath: String = str(sdata.get("model", ""))
		if ResourceLoader.exists(spath):
			var spacked: PackedScene = load(spath) as PackedScene
			if spacked != null:
				var sinst: Node3D = spacked.instantiate() as Node3D
				_left_hand_socket.add_child(sinst)
				sinst.position = Vector3(0.04, 0.05, -0.05)
				sinst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				sinst.scale = Vector3(0.60, 0.60, 0.60)
				_left_weapon_node = sinst


## Smoothly switches between Idle, Walk, Jog, and Sprint states based on 0..1 speed.
func set_locomotion_speed(normalized_speed: float) -> void:
	if _state_playback == null:
		return
	var target_state: String = "Idle"
	if normalized_speed >= 0.85:
		target_state = "Sprint"
	elif normalized_speed >= 0.55:
		target_state = "Jog"
	elif normalized_speed >= 0.15:
		target_state = "Walk"
	_current_loco_state = target_state
	_state_playback.travel(target_state)


## Transitions cleanly to any named AnimationTree state.
func travel(state_name: String) -> void:
	if _state_playback == null:
		return
	_state_playback.travel(state_name)


## Immediately triggers an action state (useful for combos & preview buttons).
func play_action(state_name: String) -> void:
	if _state_playback == null:
		return
	_state_playback.start(state_name)


func get_active_state() -> String:
	if _state_playback == null:
		return ""
	return String(_state_playback.get_current_node())


func _prepare_base_meshes(base_root: Node, is_female: bool, skin_tone: String, outfit_name: String, hair_color: Color) -> void:
	var skin_file: String = ""
	if is_female:
		skin_file = "T_Superhero_Female_Light_BaseColor.png" if skin_tone == "light" else "T_Superhero_Female_Dark_BaseColor.png"
	else:
		skin_file = "T_Superhero_Male_Ligh.png" if skin_tone == "light" else "T_Superhero_Male_Dark.png"

	var skin_tex: Texture2D = load(BASE_DIR + skin_file) as Texture2D if ResourceLoader.exists(BASE_DIR + skin_file) else null

	# Build exact allowed bone-index whitelist so ZERO skin pokes through shoulders/chest/gloves!
	var allowed_bones: Dictionary = {}
	var head_bones: PackedStringArray = PackedStringArray(["Head", "neck_01"])
	for bname in head_bones:
		var idx: int = _skeleton.find_bone(bname)
		if idx != -1:
			allowed_bones[idx] = true

	# Peasant sleeves stop at mid-forearm, so Peasant keeps bare hands, fingers, & wrist end of lowerarm;
	# Ranger already has full gloved hands, so Ranger keeps ONLY Head & Neck!
	var forearm_bones: Dictionary = {}
	if outfit_name == "peasant":
		for b_idx in _skeleton.get_bone_count():
			var bn: String = _skeleton.get_bone_name(b_idx).to_lower()
			if bn.begins_with("hand_") or bn.begins_with("index_") or bn.begins_with("middle_") or bn.begins_with("ring_") or bn.begins_with("pinky_") or bn.begins_with("thumb_"):
				allowed_bones[b_idx] = true
			elif bn.begins_with("lowerarm_"):
				forearm_bones[b_idx] = true

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(base_root, meshes)
	for mi in meshes:
		var lower_name: String = mi.name.to_lower()
		if lower_name.contains("eyebrow"):
			_tint_all_surfaces(mi, hair_color)
		elif lower_name.contains("eye"):
			continue
		else:
			if mi.mesh != null:
				var filtered: ArrayMesh = _build_bone_filtered_mesh(mi.mesh, allowed_bones, forearm_bones, 0.46 if is_female else 0.50)
				if filtered.get_surface_count() > 0:
					mi.mesh = filtered
			if skin_tex != null:
				_replace_albedo_texture(mi, skin_tex)


## Rebuilds the base body mesh keeping ONLY triangles whose vertices are dominated by allowed_bones.
## Explicitly preserves standard vertex/skinning channels and strips extra custom UV/color channels
## so both Male and Female glTFs rebuild identically without format errors.
func _build_bone_filtered_mesh(src_mesh: Mesh, allowed_bones: Dictionary, forearm_bones: Dictionary, cuff_x: float) -> ArrayMesh:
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
			var forearm_w: float = 0.0
			var base_off: int = vi * bones_per_vert
			for k in bones_per_vert:
				var w: float = weights_arr[base_off + k]
				var b_id: int = bones_arr[base_off + k]
				if w > 0.001:
					if allowed_bones.has(b_id):
						allowed_w += w
					elif forearm_bones.has(b_id):
						forearm_w += w
			var is_past_cuff: bool = absf(verts[vi].x) >= cuff_x
			var total_w: float = allowed_w + (forearm_w if is_past_cuff else 0.0)
			vert_allowed[vi] = 1 if total_w >= 0.45 else 0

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


func _attach_outfit_meshes(gltf_path: String, outfit_name: String, variant: int, show_hood: bool, show_pauldrons: bool) -> void:
	if not ResourceLoader.exists(gltf_path):
		push_warning("ModularCharacterRig: Missing outfit " + gltf_path)
		return
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return
	var temp_inst: Node = packed.instantiate()

	var alt_tex_path: String = ""
	if outfit_name == "peasant":
		alt_tex_path = OUTFIT_DIR + ("T_Peasant_2_BaseColor.png" if variant == 2 else "T_Peasant_BaseColor.png")
	else:
		alt_tex_path = OUTFIT_DIR + ("T_Ranger_3_BaseColor.png" if variant == 2 else "T_Ranger_BaseColor.png")
	var outfit_tex: Texture2D = load(alt_tex_path) as Texture2D if ResourceLoader.exists(alt_tex_path) else null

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
		if outfit_tex != null:
			_replace_albedo_texture(mi, outfit_tex)

	temp_inst.free()


func _attach_hair_mesh(gltf_path: String, tint: Color) -> void:
	if not ResourceLoader.exists(gltf_path):
		return
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return
	var temp_inst: Node = packed.instantiate()
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(temp_inst, meshes)
	for mi in meshes:
		mi.get_parent().remove_child(mi)
		_skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		_tint_all_surfaces(mi, tint)
	temp_inst.free()


func _setup_animation_tree(base_root: Node) -> void:
	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	if anim_hub == null:
		return
	_anim_player = anim_hub.call("find_animation_player", base_root) as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "HeroAnimPlayer"
		base_root.add_child(_anim_player)

	_anim_player.root_node = _anim_player.get_path_to(base_root)
	var lib: AnimationLibrary = anim_hub.call("create_retargeted_library", _skeleton, base_root) as AnimationLibrary
	if _anim_player.has_animation_library("ual"):
		_anim_player.remove_animation_library("ual")
	_anim_player.add_animation_library("ual", lib)

	# Build explicit StateMachine with direct smooth transitions between all locomotion & combat clips
	_anim_tree = AnimationTree.new()
	_anim_tree.name = "HeroAnimTree"
	base_root.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)

	var sm := AnimationNodeStateMachine.new()

	var loco_states: Dictionary = {
		"Idle": "ual/Sword_Idle",
		"Walk": "ual/Walk_Loop",
		"Jog": "ual/Jog_Fwd_Loop",
		"Sprint": "ual/Sprint_Loop",
		"Block": "ual/Sword_Block",
	}
	var lx: float = 160.0
	for sname in loco_states.keys():
		sm.add_node(str(sname), _make_anim_node(str(loco_states[sname])), Vector2(lx, 60.0))
		lx += 130.0

	# Connect every locomotion/block state bidirectionally for instant smooth blending
	var loco_names: Array = loco_states.keys()
	for a in loco_names:
		for b in loco_names:
			if a != b:
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = 0.14
				sm.add_transition(str(a), str(b), tr)

	var action_states: Dictionary = {
		"Jump": "ual/Jump_Loop",
		"Roll": "ual/Roll",
		"Attack_A": "ual/Sword_Regular_A",
		"Attack_B": "ual/Sword_Regular_B",
		"Attack_C": "ual/Sword_Regular_C",
		"Attack_Heavy": "ual/Sword_Heavy_Combo",
		"Cast": "ual/Spell_Simple_Shoot",
		"Consume": "ual/Consume",
		"Interact": "ual/Interact",
		"Hurt": "ual/Hit_Chest",
		"Death": "ual/Death01",
	}

	var ax: float = 160.0
	for sname in action_states.keys():
		sm.add_node(str(sname), _make_anim_node(str(action_states[sname])), Vector2(ax, 240.0))
		ax += 110.0

		var t_in := AnimationNodeStateMachineTransition.new()
		t_in.xfade_time = 0.08
		sm.add_transition("Idle", str(sname), t_in)

		if sname != "Death":
			var t_out := AnimationNodeStateMachineTransition.new()
			t_out.xfade_time = 0.14
			if sname != "Jump":
				t_out.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
				t_out.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
			sm.add_transition(str(sname), "Idle", t_out)

	var t_start := AnimationNodeStateMachineTransition.new()
	t_start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Idle", t_start)

	_anim_tree.tree_root = sm
	_anim_tree.active = true
	_state_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback


func _make_anim_node(clip_name: String) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = StringName(clip_name)
	return n


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


func _replace_albedo_texture(mi: MeshInstance3D, tex: Texture2D) -> void:
	for surf in mi.get_surface_override_material_count():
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
