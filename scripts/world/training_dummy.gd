extends Node3D
class_name TrainingDummy
## Village training dummy for testing melee combos, heavy attacks, and spells.

var _wobble: float = 0.0
var _wobble_axis: Vector3 = Vector3.RIGHT


func _ready() -> void:
	add_to_group("damageable")


func _process(delta: float) -> void:
	if _wobble > 0.001:
		_wobble = lerpf(_wobble, 0.0, 9.0 * delta)
		rotation.x = sin(_wobble * 24.0) * _wobble * 0.45 * _wobble_axis.z
		rotation.z = sin(_wobble * 24.0) * _wobble * 0.45 * _wobble_axis.x
	else:
		rotation.x = 0.0
		rotation.z = 0.0


func take_damage(amount: int, knockback: Vector3 = Vector3.ZERO, is_crit: bool = false) -> void:
	_wobble = 1.0
	if knockback.length() > 0.1:
		_wobble_axis = knockback.normalized()
	var col := Color(1.0, 0.85, 0.2) if is_crit else Color(0.95, 0.95, 1.0)
	DamageNumber.spawn(get_tree().current_scene, global_position + Vector3(0, 2.0, 0), str(amount), col, is_crit)
