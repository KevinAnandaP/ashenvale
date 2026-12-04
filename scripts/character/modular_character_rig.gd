class_name ModularCharacterRig
extends Node3D
## Unified 65-bone Quaternius Character Rig supporting:
## - Male / Female base head, eyes, eyebrows, and hands (body triangles masked cleanly so outfits NEVER clip)
## - Light / Dark skin textures
## - Modular Peasant / Ranger outfits with 2 color variants + Hood & Pauldrons toggles
## - Rigged-to-Head-Bone Hairstyles + Beard with custom hair color tint
## - Right-hand (hand_r) and Left-hand (hand_l) KayKit weapon & shield sockets
## - Verified AnimationTree (BlendSpace1D locomotion + StateMachine combat/dodge/block/cast)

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

	# Clear previous rig completely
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

	# 1. Instantiate Base Character (provides master 65-bone Skeleton3D + Head, Eyes, Eyebrows, Hands)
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

	# Strip covered body triangles from base mesh (keeps ONLY head/neck/hands -> zero clipping!)
	# and apply Light or Dark skin texture.
	_prepare_base_meshes(base_root, is_female, skin_tone, hair_color)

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

	# 5. Build AnimationPlayer + AnimationTree (BlendSpace1D locomotion + combat StateMachine)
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

	# Main weapon
	if not weapon_id.is_empty() and weapon_catalog.has(weapon_id):
		var wdata: Dictionary = weapon_catalog[weapon_id] as Dictionary
		var wpath: String = str(wdata.get("model", ""))
		var archetype: String = str(wdata.get("archetype", "melee"))
		if ResourceLoader.exists(wpath):
			var packed: PackedScene = load(wpath) as PackedScene
			if packed != null:
				var inst: Node3D = packed.instantiate() as Node3D
				if archetype == "ranged":
					# Bows are held in the left hand!
					_left_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.08, 0.02)
					inst.rotation_degrees = Vector3(-90.0, 0.0, 90.0)
					inst.scale = Vector3(1.05, 1.05, 1.05)
					_left_weapon_node = inst
				else:
					_right_hand_socket.add_child(inst)
					inst.position = Vector3(0.0, 0.09, 0.02)
					inst.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
					inst.scale = Vector3(1.08, 1.08, 1.08)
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
				sinst.position = Vector3(-0.04, 0.06, 0.08)
				sinst.rotation_degrees = Vector3(0.0, 90.0, 90.0)
				sinst.scale = Vector3(1.0, 1.0, 1.0)
				_left_weapon_node = sinst


## Sets locomotion blend value: 0.0 = Idle, 0.35 = Walk, 0.7 = Jog, 1.0 = Sprint.
func set_locomotion_speed(normalized_speed: float) -> void:
	if _anim_tree == null:
		return
	_anim_tree.set("parameters/Locomotion/blend_position", clampf(normalized_speed, 0.0, 1.0))


## Transitions the AnimationTree state machine cleanly to a named state.
func travel(state_name: String) -> void:
	if _state_playback == null:
		return
	_state_playback.travel(state_name)


## Forces an immediate restart of an action state (great for 3-hit combos or preview buttons).
func play_action(state_name: String) -> void:
	if _state_playback == null:
		return
	_state_playback.start(state_name)


func get_active_state() -> String:
	if _state_playback == null:
		return ""
	return String(_state_playback.get_current_node())


func _prepare_base_meshes(base_root: Node, is_female: bool, skin_tone: String, hair_color: Color) -> void:
	var skin_file: String = ""
	if is_female:
		skin_file = "T_Superhero_Female_Light_BaseColor.png" if skin_tone == "light" else "T_Superhero_Female_Dark_BaseColor.png"
	else:
		skin_file = "T_Superhero_Male_Ligh.png" if skin_tone == "light" else "T_Superhero_Male_Dark.png"

	var skin_tex: Texture2D = load(BASE_DIR + skin_file) as Texture2D if ResourceLoader.exists(BASE_DIR + skin_file) else null

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(base_root, meshes)
	for mi in meshes:
		var lower_name: String = mi.name.to_lower()
		if lower_name.contains("eyebrow"):
			_tint_all_surfaces(mi, hair_color)
		elif lower_name.contains("eye"):
			continue # Keep original eyes
		else:
			# Main base body mesh: keep ONLY Head/Neck + Hands so outfits never clip!
			if mi.mesh != null:
				mi.mesh = _build_head_and_hands_mesh(mi.mesh, is_female)
			if skin_tex != null:
				_replace_albedo_texture(mi, skin_tex)


func _build_head_and_hands_mesh(src_mesh: Mesh, is_female: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	var neck_cut_y: float = 1.43 if is_female else 1.48
	var hand_cut_x: float = 0.64 if is_female else 0.69

	for s in src_mesh.get_surface_count():
		var arrays: Array = src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		if verts.is_empty() or indices.is_empty():
			continue

		var kept_indices := PackedInt32Array()
		var i: int = 0
		while i + 2 < indices.size():
			var a: Vector3 = verts[indices[i]]
			var b: Vector3 = verts[indices[i + 1]]
			var c: Vector3 = verts[indices[i + 2]]
			var keep_a: bool = a.y >= neck_cut_y or absf(a.x) >= hand_cut_x
			var keep_b: bool = b.y >= neck_cut_y or absf(b.x) >= hand_cut_x
			var keep_c: bool = c.y >= neck_cut_y or absf(c.x) >= hand_cut_x
			if keep_a or keep_b or keep_c:
				kept_indices.append(indices[i])
				kept_indices.append(indices[i + 1])
				kept_indices.append(indices[i + 2])
			i += 3

		if kept_indices.is_empty():
			continue
		var new_arrays: Array = arrays.duplicate()
		new_arrays[Mesh.ARRAY_INDEX] = kept_indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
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

	# Build AnimationTree StateMachine with BlendSpace1D locomotion
	_anim_tree = AnimationTree.new()
	_anim_tree.name = "HeroAnimTree"
	base_root.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)

	var sm := AnimationNodeStateMachine.new()

	# 1. Locomotion BlendSpace1D (Idle -> Walk -> Jog -> Sprint)
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 1.0
	loco.add_blend_point(_make_anim_node("ual/Sword_Idle"), 0.0)
	loco.add_blend_point(_make_anim_node("ual/Walk_Loop"), 0.35)
	loco.add_blend_point(_make_anim_node("ual/Jog_Fwd_Loop"), 0.7)
	loco.add_blend_point(_make_anim_node("ual/Sprint_Loop"), 1.0)
	sm.add_node("Locomotion", loco, Vector2(200, 120))

	# 2. Action & Combat States
	var states: Dictionary = {
		"Jump": "ual/Jump_Loop",
		"Roll": "ual/Roll",
		"Block": "ual/Idle_Shield_Loop",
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

	var y_off: float = 0.0
	for sname in states.keys():
		var clip: String = str(states[sname])
		sm.add_node(str(sname), _make_anim_node(clip), Vector2(480, y_off))
		y_off += 70.0

		var t_to := AnimationNodeStateMachineTransition.new()
		t_to.xfade_time = 0.10
		sm.add_transition("Locomotion", str(sname), t_to)

		# Auto-return to Locomotion at end of one-shot actions (except looping Jump/Block and terminal Death)
		if sname != "Death":
			var t_back := AnimationNodeStateMachineTransition.new()
			t_back.xfade_time = 0.14
			if sname != "Jump" and sname != "Block":
				t_back.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
				t_back.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
			sm.add_transition(str(sname), "Locomotion", t_back)

	var t_start := AnimationNodeStateMachineTransition.new()
	t_start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Locomotion", t_start)

	_anim_tree.tree_root = sm
	_anim_tree.active = true
	_state_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	set_locomotion_speed(0.0)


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
