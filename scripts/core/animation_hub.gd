extends Node
## Loads & caches Quaternius Universal Animation Library 1 & 2 once,
## normalizes loop flags, and retargets tracks cleanly to any compatible Skeleton3D.

const UAL1_PATH := "res://assets/models/animations/UAL1_Standard.glb"
const UAL2_PATH := "res://assets/models/animations/UAL2_Standard.glb"

const LOOPING_ANIMS: PackedStringArray = [
	"Idle",
	"Idle_Loop",
	"Sword_Idle",
	"Sword_Block",
	"Idle_Shield",
	"Idle_Shield_Loop",
	"Walk",
	"Walk_Loop",
	"Walk_Formal",
	"Walk_Formal_Loop",
	"Jog_Fwd",
	"Jog_Fwd_Loop",
	"Sprint",
	"Sprint_Loop",
	"Jump_Loop",
	"Jump",
	"Crouch_Idle",
	"Crouch_Idle_Loop",
	"Crouch_Fwd",
	"Crouch_Fwd_Loop",
	"Spell_Simple_Idle",
	"Spell_Simple_Idle_Loop",
	"Zombie_Idle",
	"Zombie_Idle_Loop",
	"Zombie_Walk_Fwd",
	"Zombie_Walk_Fwd_Loop",
	"Idle_Talking",
	"Idle_Talking_Loop",
	"Idle_FoldArms",
	"Idle_FoldArms_Loop",
	"Idle_Lantern",
	"Idle_Lantern_Loop",
	"Idle_Torch",
	"Idle_Torch_Loop",
	"Pistol_Idle",
	"Pistol_Idle_Loop",
	"Block_Shield_Walk",
	"Block_Sword_Walk",
]

## Lower-body bones driven by Walk_Loop when compositing Block-Walk clips!
const LOWER_BODY_BONES: PackedStringArray = [
	"root",
	"pelvis",
	"thigh_l",
	"calf_l",
	"foot_l",
	"ball_l",
	"ball_leaf_l",
	"thigh_r",
	"calf_r",
	"foot_r",
	"ball_r",
	"ball_leaf_r",
]

## Repeatable one-shot action clips get a "_Alt" alias so ModularCharacterRig can
## ping-pong between them and crossfade seamlessly on rapid repeats without calling stop()!
const REPEATABLE_ALT_CLIPS: PackedStringArray = [
	"Pistol_Shoot",
	"Bow_Volley_Draw",
	"Spell_Simple_Shoot",
	"Spell_Simple_Enter",
	"OverhandThrow",
	"Sword_Dash",
	"Sword_Attack",
	"Sword_Regular_B",
	"Heavy_Cleave_A",
	"Heavy_Cleave_B",
	"Heavy_Overhead_Smash",
	"Axe_Overhead_Chop",
	"Claw_Rip",
	"Shield_Dash",
	"Shield_OneShot",
	"Roll",
	"Hit_Chest",
	"Punch_Jab",
	"Punch_Cross",
	"Melee_Hook",
]

var _master_library: AnimationLibrary = null


func _ready() -> void:
	_build_master_library()


func get_animation_count() -> int:
	if _master_library == null:
		return 0
	return _master_library.get_animation_list().size()


func _build_master_library() -> void:
	_master_library = AnimationLibrary.new()
	_merge_glb(UAL1_PATH)
	_merge_glb(UAL2_PATH)
	_synthesize_weapon_clips()


func _get_any_anim(names: PackedStringArray) -> Animation:
	for nm in names:
		if _master_library.has_animation(nm):
			return _master_library.get_animation(nm)
	return null


func _synthesize_weapon_clips() -> void:
	# Extract 3 distinct heavy swings out of the 4.33s Sword_Heavy_Combo!
	var src_hc: Animation = _get_any_anim(PackedStringArray(["Sword_Heavy_Combo"]))
	if src_hc != null:
		_add_sliced_clip("Heavy_Cleave_A", src_hc, 0.06, 0.90, false)
		_add_sliced_clip("Heavy_Cleave_B", src_hc, 0.95, 2.10, false)
		_add_sliced_clip("Heavy_Overhead_Smash", src_hc, 2.15, 3.92, false)

	# Authentic overhead battle-axe / maul chop from TreeChopping (Godot glTF strips _Loop!)
	var src_chop: Animation = _get_any_anim(PackedStringArray(["TreeChopping", "TreeChopping_Loop"]))
	if src_chop != null:
		_add_sliced_clip("Axe_Overhead_Chop", src_chop, 0.00, 0.72, false)

	# Ferocious lunging claw/dagger rip from Zombie_Scratch
	var src_claw: Animation = _get_any_anim(PackedStringArray(["Zombie_Scratch"]))
	if src_claw != null:
		_add_sliced_clip("Claw_Rip", src_claw, 0.24, 1.32, false)

	# Dramatic multi-arrow bow draw & release from Pistol_Reload
	var src_rel: Animation = _get_any_anim(PackedStringArray(["Pistol_Reload"]))
	if src_rel != null:
		_add_sliced_clip("Bow_Volley_Draw", src_rel, 0.12, 1.24, false)

	# Upper/Lower-body composite Block-Walk clips so feet actively stride while holding shield/sword guard!
	var walk_src: Animation = _get_any_anim(PackedStringArray(["Walk", "Walk_Loop"]))
	if walk_src != null:
		var shield_src: Animation = _get_any_anim(PackedStringArray(["Idle_Shield", "Idle_Shield_Loop"]))
		if shield_src != null:
			var bw_shield: Animation = _composite_lower_upper(walk_src, shield_src, true)
			if bw_shield != null:
				_master_library.add_animation("Block_Shield_Walk", bw_shield)
		var sword_blk_src: Animation = _get_any_anim(PackedStringArray(["Sword_Block"]))
		if sword_blk_src != null:
			var bw_sword: Animation = _composite_lower_upper(walk_src, sword_blk_src, true)
			if bw_sword != null:
				_master_library.add_animation("Block_Sword_Walk", bw_sword)

	# Register zero-pop "_Alt" aliases for rapid repeat crossfades
	for clip_name in REPEATABLE_ALT_CLIPS:
		if _master_library.has_animation(clip_name):
			var alt_name: String = clip_name + "_Alt"
			if not _master_library.has_animation(alt_name):
				var dup: Animation = _master_library.get_animation(clip_name).duplicate(true) as Animation
				if dup != null:
					dup.loop_mode = Animation.LOOP_NONE
					_master_library.add_animation(alt_name, dup)


## Composites lower-body stride tracks from lower_src with upper-body guard/pose tracks from upper_src.
## Upper-body breathing is sampled smoothly in a seamless ping-pong across lower_src's loop length!
func _composite_lower_upper(lower_src: Animation, upper_src: Animation, should_loop: bool) -> Animation:
	if lower_src == null or upper_src == null:
		return null
	var dur: float = lower_src.length
	var dst := Animation.new()
	dst.length = dur
	dst.step = lower_src.step
	dst.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE

	# 1. Copy all lower-body bone tracks verbatim from Walk_Loop
	for t in lower_src.get_track_count():
		var ttype: Animation.TrackType = lower_src.track_get_type(t)
		if ttype != Animation.TYPE_POSITION_3D and ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_SCALE_3D:
			continue
		var bone_name: String = _extract_bone_name(String(lower_src.track_get_path(t)))
		if not LOWER_BODY_BONES.has(bone_name):
			continue
		if lower_src.track_get_key_count(t) == 0:
			continue
		var dt: int = dst.add_track(ttype)
		dst.track_set_path(dt, lower_src.track_get_path(t))
		dst.track_set_interpolation_type(dt, lower_src.track_get_interpolation_type(t))
		dst.track_set_interpolation_loop_wrap(dt, true)
		for k in lower_src.track_get_key_count(t):
			var kt: float = lower_src.track_get_key_time(t, k)
			if ttype == Animation.TYPE_POSITION_3D:
				dst.position_track_insert_key(dt, kt, lower_src.track_get_key_value(t, k) as Vector3)
			elif ttype == Animation.TYPE_ROTATION_3D:
				dst.rotation_track_insert_key(dt, kt, lower_src.track_get_key_value(t, k) as Quaternion)
			elif ttype == Animation.TYPE_SCALE_3D:
				dst.scale_track_insert_key(dt, kt, lower_src.track_get_key_value(t, k) as Vector3)

	# 2. Sample all upper-body bone tracks from upper_src with seamless ping-pong across dur
	var sample_steps: int = 16
	var upper_span: float = minf(upper_src.length * 0.45, 0.65)
	for t in upper_src.get_track_count():
		var ttype: Animation.TrackType = upper_src.track_get_type(t)
		if ttype != Animation.TYPE_POSITION_3D and ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_SCALE_3D:
			continue
		var bone_name: String = _extract_bone_name(String(upper_src.track_get_path(t)))
		if bone_name.is_empty() or LOWER_BODY_BONES.has(bone_name):
			continue
		if upper_src.track_get_key_count(t) == 0:
			continue
		var dt: int = dst.add_track(ttype)
		dst.track_set_path(dt, upper_src.track_get_path(t))
		dst.track_set_interpolation_type(dt, upper_src.track_get_interpolation_type(t))
		dst.track_set_interpolation_loop_wrap(dt, true)
		for s in range(sample_steps + 1):
			var frac: float = float(s) / float(sample_steps)
			var dst_t: float = frac * dur
			# Smooth cosine ping-pong: starts & ends at exact same t=0 guard pose for zero loop seam!
			var ping: float = 0.5 - 0.5 * cos(frac * TAU)
			var src_t: float = clampf(ping * upper_span, 0.0, upper_src.length)
			if ttype == Animation.TYPE_POSITION_3D:
				dst.position_track_insert_key(dt, dst_t, upper_src.position_track_interpolate(t, src_t))
			elif ttype == Animation.TYPE_ROTATION_3D:
				dst.rotation_track_insert_key(dt, dst_t, upper_src.rotation_track_interpolate(t, src_t))
			elif ttype == Animation.TYPE_SCALE_3D:
				dst.scale_track_insert_key(dt, dst_t, upper_src.scale_track_interpolate(t, src_t))
	return dst


func _extract_bone_name(track_path: String) -> String:
	var colon_idx: int = track_path.find(":")
	if colon_idx == -1:
		return ""
	return track_path.substr(colon_idx + 1)


func _add_sliced_clip(clip_name: String, src: Animation, start_t: float, end_t: float, should_loop: bool) -> void:
	if src == null or _master_library.has_animation(clip_name):
		return
	var sliced: Animation = _slice_animation(src, start_t, end_t, should_loop)
	if sliced != null:
		_master_library.add_animation(clip_name, sliced)


func _slice_animation(src: Animation, start_t: float, end_t: float, should_loop: bool) -> Animation:
	var s_t: float = clampf(start_t, 0.0, src.length)
	var e_t: float = clampf(end_t, s_t + 0.05, src.length)
	var dur: float = e_t - s_t
	var dst := Animation.new()
	dst.length = dur
	dst.step = src.step
	dst.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE

	for t in src.get_track_count():
		var ttype: Animation.TrackType = src.track_get_type(t)
		if ttype != Animation.TYPE_POSITION_3D and ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_SCALE_3D:
			continue
		if src.track_get_key_count(t) == 0:
			continue
		var dt: int = dst.add_track(ttype)
		dst.track_set_path(dt, src.track_get_path(t))
		dst.track_set_interpolation_type(dt, src.track_get_interpolation_type(t))
		dst.track_set_interpolation_loop_wrap(dt, src.track_get_interpolation_loop_wrap(t))

		if ttype == Animation.TYPE_POSITION_3D:
			dst.position_track_insert_key(dt, 0.0, src.position_track_interpolate(t, s_t))
			for k in src.track_get_key_count(t):
				var kt: float = src.track_get_key_time(t, k)
				if kt > s_t + 0.002 and kt < e_t - 0.002:
					dst.position_track_insert_key(dt, kt - s_t, src.track_get_key_value(t, k) as Vector3)
			dst.position_track_insert_key(dt, dur, src.position_track_interpolate(t, e_t))
		elif ttype == Animation.TYPE_ROTATION_3D:
			dst.rotation_track_insert_key(dt, 0.0, src.rotation_track_interpolate(t, s_t))
			for k in src.track_get_key_count(t):
				var kt: float = src.track_get_key_time(t, k)
				if kt > s_t + 0.002 and kt < e_t - 0.002:
					dst.rotation_track_insert_key(dt, kt - s_t, src.track_get_key_value(t, k) as Quaternion)
			dst.rotation_track_insert_key(dt, dur, src.rotation_track_interpolate(t, e_t))
		elif ttype == Animation.TYPE_SCALE_3D:
			dst.scale_track_insert_key(dt, 0.0, src.scale_track_interpolate(t, s_t))
			for k in src.track_get_key_count(t):
				var kt: float = src.track_get_key_time(t, k)
				if kt > s_t + 0.002 and kt < e_t - 0.002:
					dst.scale_track_insert_key(dt, kt - s_t, src.track_get_key_value(t, k) as Vector3)
			dst.scale_track_insert_key(dt, dur, src.scale_track_interpolate(t, e_t))
	return dst


func _merge_glb(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AnimationHub: Missing animation file at " + path)
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	var ap: AnimationPlayer = find_animation_player(inst)
	if ap != null:
		for lib_name in ap.get_animation_library_list():
			var lib: AnimationLibrary = ap.get_animation_library(lib_name)
			for anim_name in lib.get_animation_list():
				if _master_library.has_animation(anim_name):
					continue
				var src: Animation = lib.get_animation(anim_name)
				var copy: Animation = src.duplicate(true) as Animation
				if copy != null:
					var base_name: String = String(anim_name).trim_suffix("_Loop").trim_suffix("_loop")
					var should_loop: bool = LOOPING_ANIMS.has(anim_name) or LOOPING_ANIMS.has(base_name) or copy.loop_mode == Animation.LOOP_LINEAR
					copy.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
					_master_library.add_animation(anim_name, copy)
	inst.free()


## Builds a retargeted AnimationLibrary whose bone tracks point to target_skeleton
## relative to the provided AnimationPlayer's root_node.
func create_retargeted_library(target_skeleton: Skeleton3D, root_node: Node) -> AnimationLibrary:
	if _master_library == null:
		_build_master_library()
	var out := AnimationLibrary.new()
	var rel_skel_path: String = String(root_node.get_path_to(target_skeleton))
	for anim_name in _master_library.get_animation_list():
		var src: Animation = _master_library.get_animation(anim_name)
		var copy: Animation = src.duplicate(true) as Animation
		if copy == null:
			continue
		for t in copy.get_track_count():
			var track_path: String = String(copy.track_get_path(t))
			var colon_idx: int = track_path.find(":")
			if colon_idx != -1:
				var bone_name: String = track_path.substr(colon_idx + 1)
				if target_skeleton.find_bone(bone_name) != -1:
					copy.track_set_path(t, NodePath(rel_skel_path + ":" + bone_name))
		out.add_animation(anim_name, copy)
	return out


func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found: Skeleton3D = find_skeleton(child)
		if found != null:
			return found
	return null


func find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found: AnimationPlayer = find_animation_player(child)
		if found != null:
			return found
	return null
