extends Label3D
class_name DamageNumber
## Floating 3D damage / heal / gold popup number.

var _velocity: Vector3 = Vector3(0.0, 2.2, 0.0)
var _life: float = 0.85
var _age: float = 0.0


static func spawn(parent: Node, world_pos: Vector3, text_val: String, color: Color = Color(1.0, 0.92, 0.35), is_crit: bool = false) -> void:
	var lbl := DamageNumber.new()
	lbl.text = text_val
	lbl.modulate = color
	lbl.outline_modulate = Color(0.08, 0.06, 0.05, 1.0)
	lbl.outline_size = 10
	lbl.font_size = 54 if is_crit else 38
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.pixel_size = 0.0085
	lbl._velocity = Vector3(randf_range(-0.6, 0.6), 2.4, randf_range(-0.6, 0.6))
	parent.add_child(lbl)
	lbl.global_position = world_pos


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	global_position += _velocity * delta
	_velocity.y -= 3.2 * delta
	var alpha := clampf(1.0 - (_age / _life), 0.0, 1.0)
	modulate.a = alpha
	outline_modulate.a = alpha
