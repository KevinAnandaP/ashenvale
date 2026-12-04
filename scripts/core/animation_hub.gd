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
