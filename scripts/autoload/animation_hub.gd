extends Node
## Loads Quaternius Universal Animation Library 1 & 2 once and binds their
## AnimationLibraries to any compatible Skeleton3D character (Player, Imp, Puglin, NPCs).

const UAL1_PATH := "res://assets/models/animations/UAL1_Standard.glb"
const UAL2_PATH := "res://assets/models/animations/UAL2_Standard.glb"

const LOOPING_ANIMS: PackedStringArray = [
	"Idle_Loop",
	"Sword_Idle",
	"Walk_Loop",
	"Jog_Fwd_Loop",
	"Sprint_Loop",
	"Jump_Loop",
	"Crouch_Idle_Loop",
	"Crouch_Fwd_Loop",
	"Spell_Simple_Idle_Loop",
	"Zombie_Idle_Loop",
	"Zombie_Walk_Fwd_Loop",
	"Idle_Talking_Loop",
	"Idle_FoldArms_Loop",
]

var _combined_library: AnimationLibrary = null


func _ready() -> void:
	_build_combined_library()


func _build_combined_library() -> void:
	_combined_library = AnimationLibrary.new()
	_merge_glb_animations(UAL1_PATH)
	_merge_glb_animations(UAL2_PATH)


func _merge_glb_animations(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AnimationHub: Missing animation GLB at " + path)
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	var ap: AnimationPlayer = _find_animation_player(inst)
	if ap != null:
		for lib_name in ap.get_animation_library_list():
			var lib: AnimationLibrary = ap.get_animation_library(lib_name)
			for anim_name in lib.get_animation_list():
				if _combined_library.has_animation(anim_name):
					continue
				var anim: Animation = lib.get_animation(anim_name).duplicate(true) as Animation
				if LOOPING_ANIMS.has(anim_name):
					anim.loop_mode = Animation.LOOP_LINEAR
				else:
					anim.loop_mode = Animation.LOOP_NONE
				_combined_library.add_animation(anim_name, anim)
	inst.free()


## Attaches an AnimationPlayer with all UAL1 + UAL2 clips retargeted to the model's Skeleton3D.
func setup_animation_player(model_root: Node) -> AnimationPlayer:
	if _combined_library == null:
		_build_combined_library()

	var ap := _find_animation_player(model_root)
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		model_root.add_child(ap)

	var skel := _find_skeleton(model_root)
	if skel == null:
		push_warning("AnimationHub: No Skeleton3D found under " + model_root.name)
		return ap

	# Point root_node to the parent of Skeleton3D so tracks like "Skeleton3D:hips" resolve cleanly.
	var skel_parent := skel.get_parent()
	if skel_parent != null:
		ap.root_node = ap.get_path_to(skel_parent)

	var lib := _retarget_library_for_skeleton(_combined_library, skel.name)
	if ap.has_animation_library("ual"):
		ap.remove_animation_library("ual")
	ap.add_animation_library("ual", lib)
	return ap


func _retarget_library_for_skeleton(source: AnimationLibrary, target_skel_name: String) -> AnimationLibrary:
	var out := AnimationLibrary.new()
	for anim_name in source.get_animation_list():
		var src_anim := source.get_animation(anim_name)
		var anim := src_anim.duplicate(true) as Animation
		for t in anim.get_track_count():
			var p := String(anim.track_get_path(t))
			var colon_idx := p.find(":")
			if colon_idx != -1:
				var bone_subpath := p.substr(colon_idx)
				anim.track_set_path(t, NodePath(target_skel_name + bone_subpath))
		out.add_animation(anim_name, anim)
	return out


func find_skeleton(root: Node) -> Skeleton3D:
	return _find_skeleton(root)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
