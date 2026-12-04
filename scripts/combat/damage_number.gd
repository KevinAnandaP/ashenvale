class_name DamageNumber
extends Node3D
## Bouncy floating 3D Alagard combat damage & status popup (crisp outline, color-coded by damage type).

const ALAGARD_PATH := "res://assets/fonts/alagard.ttf"

static var _cached_font: Font = null

var _label: Label3D = null
var _vel := Vector3.ZERO
var _elapsed: float = 0.0
var _duration: float = 0.85
var _base_scale: float = 1.0


static func spawn(parent: Node, world_pos: Vector3, text: String, kind: String = "normal") -> DamageNumber:
	if parent == null:
		return null
	var dn := DamageNumber.new()
	parent.add_child(dn)
	dn.global_position = world_pos + Vector3(randf_range(-0.28, 0.28), randf_range(0.05, 0.28), randf_range(-0.28, 0.28))
	dn._setup(text, kind)
	return dn


func _setup(text: String, kind: String) -> void:
	if _cached_font == null and ResourceLoader.exists(ALAGARD_PATH):
		_cached_font = load(ALAGARD_PATH) as Font

	_label = Label3D.new()
	_label.text = text
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.shaded = false
	_label.render_priority = 8
	_label.outline_size = 10
	_label.outline_modulate = Color(0.05, 0.03, 0.02, 0.96)
	if _cached_font != null:
		_label.font = _cached_font

	match kind:
		"crit":
			_label.font_size = 56
			_label.modulate = Color(1.0, 0.84, 0.22)
			_base_scale = 1.25
			_duration = 1.05
		"fire":
			_label.font_size = 48
			_label.modulate = Color(1.0, 0.46, 0.14)
			_base_scale = 1.1
		"lightning":
			_label.font_size = 48
			_label.modulate = Color(0.48, 0.92, 1.0)
			_base_scale = 1.1
		"arcane":
			_label.font_size = 44
			_label.modulate = Color(0.84, 0.56, 1.0)
			_base_scale = 1.05
		"nature":
			_label.font_size = 46
			_label.modulate = Color(0.44, 0.98, 0.48)
			_base_scale = 1.08
		"starlight":
			_label.font_size = 50
			_label.modulate = Color(0.68, 0.95, 1.0)
			_base_scale = 1.15
		"mana":
			_label.font_size = 42
			_label.modulate = Color(0.46, 0.78, 1.0)
			_base_scale = 1.0
		"heal":
			_label.font_size = 44
			_label.modulate = Color(0.42, 0.98, 0.54)
			_base_scale = 1.0
		"parry":
			_label.font_size = 50
			_label.modulate = Color(1.0, 0.92, 0.46)
			_base_scale = 1.15
		_:
			_label.font_size = 42
			_label.modulate = Color(0.99, 0.97, 0.88)
			_base_scale = 1.0

	_label.pixel_size = 0.0085
	add_child(_label)
	_vel = Vector3(randf_range(-0.65, 0.65), randf_range(2.3, 3.0), randf_range(-0.65, 0.65))


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	global_position += _vel * delta
	_vel.y -= 3.8 * delta
	var t: float = _elapsed / _duration
	var pop: float = lerpf(1.45, 1.0, clampf(t * 4.5, 0.0, 1.0)) * _base_scale
	scale = Vector3(pop, pop, pop)
	if _label != null:
		var a: float = clampf(1.0 - smoothstep(0.55, 1.0, t), 0.0, 1.0)
		_label.modulate.a = a
		_label.outline_modulate.a = a * 0.96
