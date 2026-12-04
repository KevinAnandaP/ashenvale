class_name EnemyRig
extends Node3D
## Modular 55-bone Bestiary Character Rig for Imp.glb and Puglin.glb.
## Applies all 3 BaseColor texture variants + Normal + ORM + glowing Emissive maps,
## calibrates Skeleton3D motion_scale for exact foot grounding, mounts KayKit weapons/shields
## on hand_r/hand_l, and plays retargeted AnimationHub clips with smooth crossfades.

const ENEMY_DIR := "res://assets/models/enemies/"
const WEAPON_HD_SHADER_PATH := "res://assets/shaders/character/stylized_weapon_hd.gdshader"

const STATE_CLIP_CANDIDATES: Dictionary = {
	"Idle": ["ual/Sword_Idle", "ual/Zombie_Idle", "ual/Idle", "ual/Idle_Loop"],
	"Idle_Feral": ["ual/Zombie_Idle", "ual/Zombie_Idle_Loop", "ual/Sword_Idle", "ual/Idle"],
	"Idle_Magic": ["ual/Spell_Simple_Idle", "ual/Spell_Simple_Idle_Loop", "ual/Sword_Idle", "ual/Idle"],
	"Idle_Bow": ["ual/Pistol_Idle", "ual/Pistol_Idle_Loop", "ual/Sword_Idle", "ual/Idle"],
	"Walk": ["ual/Walk", "ual/Walk_Loop", "ual/Zombie_Walk_Fwd"],
	"Jog": ["ual/Jog_Fwd", "ual/Jog_Fwd_Loop", "ual/Walk"],
	"Sprint": ["ual/Sprint", "ual/Sprint_Loop", "ual/Jog_Fwd"],
	"Block": ["ual/Idle_Shield", "ual/Idle_Shield_Loop", "ual/Sword_Block"],
	"Attack_A": ["ual/Sword_Regular_A", "ual/Sword_Attack"],
	"Attack_B": ["ual/Sword_Regular_B", "ual/Sword_Attack"],
	"Attack_C": ["ual/Sword_Regular_C", "ual/Sword_Attack"],
	"Heavy_Chop": ["ual/Axe_Overhead_Chop", "ual/Heavy_Cleave_A", "ual/Sword_Attack"],
	"Heavy_Cleave": ["ual/Heavy_Cleave_A", "ual/Sword_Attack"],
	"Heavy_Spin": ["ual/Heavy_Cleave_B", "ual/Sword_Regular_C", "ual/Sword_Attack"],
	"Heavy_Smash": ["ual/Heavy_Overhead_Smash", "ual/Sword_Heavy_Combo", "ual/Sword_Attack"],
	"Claw_Rip": ["ual/Claw_Rip", "ual/Zombie_Scratch", "ual/Melee_Hook"],
	"Shield_Dash": ["ual/Shield_Dash", "ual/Sword_Dash"],
	"Bow_Shoot": ["ual/Pistol_Shoot", "ual/OverhandThrow"],
	"Spell_Cast": ["ual/Spell_Simple_Shoot", "ual/OverhandThrow"],
	"Spell_Heavy": ["ual/OverhandThrow", "ual/Spell_Simple_Enter"],
	"Spell_Channel": ["ual/Spell_Simple_Enter", "ual/Spell_Simple_Shoot"],
	"Hurt": ["ual/Hit_Chest", "ual/Hit_Head"],
	"Stagger": ["ual/Hit_Knockback", "ual/Idle_Shield_Break", "ual/Hit_Chest"],
	"Death": ["ual/Death01"],
}

static var _packed_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _weapon_shader: Shader = null

var _rig_container: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _right_hand_socket: BoneAttachment3D = null
var _left_hand_socket: BoneAttachment3D = null
var _head_socket: BoneAttachment3D = null
var _body_materials: Array[StandardMaterial3D] = []
var _base_emissive_energy: float = 1.6
var _base_emissive_color := Color(1.0, 0.72, 0.28)
var _current_state: String = ""
var _enraged: bool = false
var _idle_state_name: String = "Idle"


func setup(
	species: String,
	texture_variant: int,
	weapon_model_path: String,
	weapon_kind: String,
	offhand_model_path: String,
	offhand_kind: String,
	emissive_color: Color,
	emissive_energy: float = 1.6
) -> void:
	_base_emissive_color = emissive_color
	_base_emissive_energy = emissive_energy

	if weapon_kind == "bow":
		_idle_state_name = "Idle_Bow"
	elif weapon_kind == "magic":
		_idle_state_name = "Idle_Magic"
	elif weapon_kind == "claw" or weapon_kind == "dagger":
		_idle_state_name = "Idle_Feral"
	else:
		_idle_state_name = "Idle"

	_rig_container = Node3D.new()
	_rig_container.name = "RigContainer"
	# Quaternius glTF rigs face +Z; rotate PI to face -Z (Godot forward)
	_rig_container.rotation.y = PI
	add_child(_rig_container)

	var is_imp: bool = (species == "imp")
	var model_path: String = ENEMY_DIR + ("Imp.glb" if is_imp else "Puglin.glb")
	var packed: PackedScene = _load_packed(model_path)
	if packed == null:
		push_error("EnemyRig: Missing enemy model " + model_path)
		return

	var base_root: Node3D = packed.instantiate() as Node3D
	_rig_container.add_child(base_root)

	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	_skeleton = anim_hub.call("find_skeleton", base_root) as Skeleton3D if anim_hub != null else null
	if _skeleton == null:
		push_error("EnemyRig: No Skeleton3D found in " + model_path)
		return

	# Calibrate motion_scale so both 0.93m Puglins and 1.68m Imps plant their boots cleanly on terrain!
	var pelvis_idx: int = _skeleton.find_bone("pelvis")
	if pelvis_idx != -1:
		var pelvis_h: float = _skeleton.get_bone_rest(pelvis_idx).origin.length()
		if pelvis_h > 0.08:
			_skeleton.motion_scale = pelvis_h / 0.918

	# Apply chosen color variant + Normal + ORM + glowing Emissive PBR material
	var prefix: String = "T_Imp_" if is_imp else "T_Puglin_"
	var v_clamped: int = clampi(texture_variant, 1, 3)
	var albedo_tex: Texture2D = _load_tex("%s%sBaseColor_%d.png" % [ENEMY_DIR, prefix, v_clamped])
	var normal_tex: Texture2D = _load_tex("%s%sNormal.png" % [ENEMY_DIR, prefix])
	var orm_tex: Texture2D = _load_tex("%s%sORM.png" % [ENEMY_DIR, prefix])
	var emis_tex: Texture2D = _load_tex("%s%sEmissive.png" % [ENEMY_DIR, prefix])
	_apply_enemy_materials(base_root, albedo_tex, normal_tex, orm_tex, emis_tex)

	# Create Head & Hand sockets
	_head_socket = BoneAttachment3D.new()
	_head_socket.bone_name = "Head"
	_skeleton.add_child(_head_socket)

	_right_hand_socket = BoneAttachment3D.new()
	_right_hand_socket.bone_name = "hand_r"
	_skeleton.add_child(_right_hand_socket)

	_left_hand_socket = BoneAttachment3D.new()
	_left_hand_socket.bone_name = "hand_l"
	_skeleton.add_child(_left_hand_socket)

	# Mount KayKit weapons & shields cleanly
	var w_scale_mult: float = 0.78 if not is_imp else 0.92
	_mount_weapon(weapon_model_path, weapon_kind, w_scale_mult)
	if not offhand_model_path.is_empty():
		_mount_offhand(offhand_model_path, offhand_kind, w_scale_mult)

	# Retarget shared AnimationHub library onto this skeleton
	_setup_animation_player(base_root)


func _apply_enemy_materials(root: Node, albedo: Texture2D, normal_t: Texture2D, orm: Texture2D, emis: Texture2D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		for surf in mi.get_surface_override_material_count():
			var mat := StandardMaterial3D.new()
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if albedo != null:
				mat.albedo_texture = albedo
			if normal_t != null:
				mat.normal_enabled = true
				mat.normal_texture = normal_t
				mat.normal_scale = 1.32
			if orm != null:
				mat.ao_enabled = true
				mat.ao_texture = orm
				mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				mat.ao_light_affect = 0.35
				mat.roughness_texture = orm
				mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				mat.metallic_texture = orm
				mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			else:
				mat.roughness = 0.62
			if emis != null:
				mat.emission_enabled = true
				mat.emission_texture = emis
				mat.emission = _base_emissive_color
				mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				mat.emission_energy_multiplier = _base_emissive_energy
			mat.rim_enabled = true
			mat.rim = 0.24
			mat.rim_tint = 0.45
			mi.set_surface_override_material(surf, mat)
			_body_materials.append(mat)


func _mount_weapon(model_path: String, kind: String, scale_mult: float) -> void:
	if model_path.is_empty():
		return
	var pk: PackedScene = _load_packed(model_path)
	if pk == null:
		return
	var inst: Node3D = pk.instantiate() as Node3D
	if kind == "bow":
		_left_hand_socket.add_child(inst)
		inst.position = Vector3(0.0, 0.08, 0.01)
		inst.basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
		inst.scale = Vector3.ONE * (0.58 * scale_mult)
	elif kind == "claw":
		_right_hand_socket.add_child(inst)
		inst.position = Vector3(0.0, 0.09, 0.005)
		inst.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0))
		inst.scale = Vector3.ONE * (0.64 * scale_mult)
	else:
		_right_hand_socket.add_child(inst)
		inst.position = Vector3(0.0, 0.07, 0.02)
		inst.basis = Basis(Vector3.RIGHT, deg_to_rad(80.0)) * Basis(Vector3.UP, deg_to_rad(-90.0))
		var base_sc: float = 0.56 if kind == "heavy" else 0.58
		inst.scale = Vector3.ONE * (base_sc * scale_mult)
	_enhance_weapon_shader(inst, kind)


func _mount_offhand(model_path: String, kind: String, scale_mult: float) -> void:
	var pk: PackedScene = _load_packed(model_path)
	if pk == null:
		return
	var sinst: Node3D = pk.instantiate() as Node3D
	_left_hand_socket.add_child(sinst)
	if kind == "shield_wood":
		sinst.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0))
		sinst.position = Vector3(-0.055, 0.04, 0.0)
		sinst.scale = Vector3.ONE * (0.76 * scale_mult)
	elif kind == "shield":
		sinst.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0))
		sinst.position = Vector3(-0.11, 0.04, 0.0)
		sinst.scale = Vector3.ONE * (0.60 * scale_mult)
	else:
		sinst.position = Vector3(0.0, 0.07, 0.02)
		sinst.basis = Basis(Vector3.RIGHT, deg_to_rad(80.0)) * Basis(Vector3.UP, deg_to_rad(-90.0))
		sinst.scale = Vector3.ONE * (0.54 * scale_mult)
	_enhance_weapon_shader(sinst, kind)


func _enhance_weapon_shader(root: Node, kind: String) -> void:
	if _weapon_shader == null and ResourceLoader.exists(WEAPON_HD_SHADER_PATH):
		_weapon_shader = load(WEAPON_HD_SHADER_PATH) as Shader
	if _weapon_shader == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		for surf in mi.get_surface_override_material_count():
			var mat: Material = mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var smat: StandardMaterial3D = mat as StandardMaterial3D
				var tpath: String = smat.albedo_texture.resource_path.to_lower() if smat.albedo_texture != null else ""
				if tpath.contains("weapons_bits") or smat.resource_name.to_lower() == "weapons":
					var sh := ShaderMaterial.new()
					sh.shader = _weapon_shader
					sh.set_shader_parameter("albedo_tex", smat.albedo_texture)
					sh.set_shader_parameter("metal_boost", 0.95)
					sh.set_shader_parameter("micro_detail_strength", 0.50)
					sh.set_shader_parameter("rim_strength", 0.32)
					sh.set_shader_parameter("gem_emission_strength", 1.7 if kind == "magic" else 1.1)
					mi.set_surface_override_material(surf, sh)


func _setup_animation_player(base_root: Node) -> void:
	var anim_hub: Node = get_node_or_null("/root/AnimationHub")
	if anim_hub == null:
		return
	_anim_player = anim_hub.call("find_animation_player", base_root) as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "EnemyAnimPlayer"
		base_root.add_child(_anim_player)

	_anim_player.root_node = _anim_player.get_path_to(base_root)
	_anim_player.playback_default_blend_time = 0.14
	var lib: AnimationLibrary = anim_hub.call("create_retargeted_library", _skeleton, base_root) as AnimationLibrary
	if _anim_player.has_animation_library("ual"):
		_anim_player.remove_animation_library("ual")
	_anim_player.add_animation_library("ual", lib)
	travel_idle(0.0)


func travel_idle(blend: float = 0.18) -> void:
	travel(_idle_state_name, blend)


func travel(state_name: String, blend: float = 0.15, speed: float = 1.0) -> void:
	var clip: String = _resolve_clip(state_name)
	if clip.is_empty():
		return
	if _current_state == state_name and _anim_player.is_playing() and _anim_player.current_animation == clip:
		if not is_equal_approx(_anim_player.speed_scale, speed):
			_anim_player.speed_scale = speed
		return
	_current_state = state_name
	_anim_player.play(clip, blend, speed)


func play_action(state_name: String, blend: float = 0.08, speed: float = 1.0) -> void:
	var clip: String = _resolve_clip(state_name)
	if clip.is_empty():
		return
	var target_clip: String = clip
	if _anim_player.is_playing() and _anim_player.current_animation == clip:
		var alt_clip: String = clip + "_Alt"
		if _anim_player.has_animation(alt_clip):
			target_clip = alt_clip
		else:
			_anim_player.seek(0.0, true)
	_current_state = state_name
	_anim_player.play(target_clip, blend, speed)


func set_animation_paused(paused: bool) -> void:
	if _anim_player != null:
		_anim_player.active = not paused


func set_hit_flash(intensity: float) -> void:
	var f: float = clampf(intensity, 0.0, 1.0)
	for mat in _body_materials:
		if f > 0.02:
			mat.albedo_color = Color(1.0, 1.0, 1.0).lerp(Color(2.4, 1.7, 1.3), f)
			mat.rim = lerpf(0.24, 1.0, f)
		else:
			mat.albedo_color = Color(1.0, 0.85, 0.75) if _enraged else Color.WHITE
			mat.rim = 0.65 if _enraged else 0.24


func set_enraged_glow(active: bool) -> void:
	_enraged = active
	for mat in _body_materials:
		mat.emission_energy_multiplier = (_base_emissive_energy * 2.6) if active else _base_emissive_energy
		mat.albedo_color = Color(1.0, 0.85, 0.75) if active else Color.WHITE
		mat.rim = 0.65 if active else 0.24


func get_right_hand_world_pos() -> Vector3:
	if _right_hand_socket != null and is_instance_valid(_right_hand_socket):
		return _right_hand_socket.global_position
	return global_position + Vector3(0.0, 1.0, 0.0)


func get_left_hand_world_pos() -> Vector3:
	if _left_hand_socket != null and is_instance_valid(_left_hand_socket):
		return _left_hand_socket.global_position
	return global_position + Vector3(0.0, 1.0, 0.0)


func get_head_world_pos() -> Vector3:
	if _head_socket != null and is_instance_valid(_head_socket):
		return _head_socket.global_position
	return global_position + Vector3(0.0, 1.4, 0.0)


func _resolve_clip(state_name: String) -> String:
	if _anim_player == null or not STATE_CLIP_CANDIDATES.has(state_name):
		return ""
	var candidates: Array = STATE_CLIP_CANDIDATES[state_name] as Array
	for c in candidates:
		var cname: String = str(c)
		if _anim_player.has_animation(cname):
			return cname
		if cname.ends_with("_Loop"):
			var stripped: String = cname.trim_suffix("_Loop")
			if _anim_player.has_animation(stripped):
				return stripped
	return ""


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


static func _load_packed(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var pk: PackedScene = load(path) as PackedScene
	if pk != null:
		_packed_cache[path] = pk
	return pk


static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t
