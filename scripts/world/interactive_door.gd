class_name InteractiveDoor
extends Node3D
## Swinging interactive medieval door for enterable houses, cottages, and the 2-story Guildhall.
## Press [E] (KB) or [X]/[Y] (Xbox) to smoothly swing the door open/closed and walk inside!

var door_title: String = "Wooden Door"
var is_open: bool = false
var open_angle_deg: float = 102.0

var _hinge: Node3D = null
var _door_body: StaticBody3D = null
var _door_col: CollisionShape3D = null
var _cur_angle: float = 0.0
var _target_angle: float = 0.0


func configure(door_gltf_filename: String, p_title: String = "House Door", p_open_angle_deg: float = 102.0) -> void:
	door_title = p_title
	open_angle_deg = p_open_angle_deg
	_build_door(door_gltf_filename)


func _ready() -> void:
	add_to_group("interactables")
	set_process(false)


func _build_door(door_gltf_filename: String) -> void:
	# Node origin sits centered in the doorway for symmetrical [E]/[Y] prompts;
	# _hinge sits at local X = -0.52 matching the GLTF hinge pivot so the door swings cleanly inward!
	_hinge = Node3D.new()
	_hinge.name = "DoorHinge"
	_hinge.position = Vector3(-0.52, 0.0, 0.0)
	add_child(_hinge)

	var path: String = "res://assets/models/village/" + door_gltf_filename
	if ResourceLoader.exists(path):
		var pk: PackedScene = load(path) as PackedScene
		if pk != null:
			var inst: Node3D = pk.instantiate() as Node3D
			_hinge.add_child(inst)

	# Thin solid leaf collider that rotates with the door AND clears cleanly while swinging/open!
	_door_body = StaticBody3D.new()
	_door_body.collision_layer = 1
	_door_body.collision_mask = 0
	_door_col = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.02, 2.15, 0.14)
	_door_col.shape = sh
	_door_col.position = Vector3(0.51, 1.075, 0.0)
	_door_body.add_child(_door_col)
	_hinge.add_child(_door_body)


func _process(delta: float) -> void:
	if _hinge == null:
		set_process(false)
		return
	if absf(_cur_angle - _target_angle) > 0.15:
		_cur_angle = lerpf(_cur_angle, _target_angle, clampf(delta * 9.5, 0.0, 1.0))
		_hinge.rotation_degrees.y = _cur_angle
	else:
		_cur_angle = _target_angle
		_hinge.rotation_degrees.y = _cur_angle
		set_process(false)


func can_interact() -> bool:
	return true


func get_interact_prompt() -> String:
	return ("Close %s" if is_open else "Open %s") % door_title


func interact(_player_node: Node) -> void:
	is_open = not is_open
	_target_angle = open_angle_deg if is_open else 0.0
	set_process(true)
	if _door_col != null:
		_door_col.disabled = is_open
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_ui", "swipe", -6.5, 0.85 if is_open else 1.05)
