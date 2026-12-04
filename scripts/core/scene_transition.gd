extends CanvasLayer
## Global stylized scene transition using assets/shaders/transition/transition.gdshader.

@onready var curtain: ColorRect = $Curtain

var _mat: ShaderMaterial = null
var _is_busy: bool = false


func _ready() -> void:
	layer = 100
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setup_shader_material()
	get_viewport().size_changed.connect(_sync_resolution)
	_sync_resolution()


func _setup_shader_material() -> void:
	var shader_path: String = "res://assets/shaders/transition/transition.gdshader"
	if not ResourceLoader.exists(shader_path):
		curtain.visible = false
		return

	var sh: Shader = load(shader_path) as Shader
	_mat = ShaderMaterial.new()
	_mat.shader = sh

	# Linear sweep gradient (left-to-right diagonal)
	var sweep := Gradient.new()
	sweep.colors = PackedColorArray([Color.BLACK, Color.WHITE])
	sweep.offsets = PackedFloat32Array([0.0, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = sweep
	grad_tex.fill = GradientTexture2D.FILL_LINEAR
	grad_tex.fill_from = Vector2(0.0, 0.25)
	grad_tex.fill_to = Vector2(1.0, 0.75)

	# Diamond/square tile shape texture
	var shape_grad := Gradient.new()
	shape_grad.colors = PackedColorArray([Color.BLACK, Color.WHITE])
	shape_grad.offsets = PackedFloat32Array([0.0, 1.0])
	var shape_tex := GradientTexture2D.new()
	shape_tex.gradient = shape_grad
	shape_tex.fill = GradientTexture2D.FILL_SQUARE
	shape_tex.fill_from = Vector2(0.5, 0.5)
	shape_tex.fill_to = Vector2(1.0, 0.5)
	shape_tex.width = 64
	shape_tex.height = 64

	_mat.set_shader_parameter("base_color", Color(0.05, 0.06, 0.09, 1.0))
	_mat.set_shader_parameter("factor", 0.0)
	_mat.set_shader_parameter("width", 0.35)
	_mat.set_shader_parameter("gradient_texture", grad_tex)
	_mat.set_shader_parameter("gradient_fixed", false)
	_mat.set_shader_parameter("shape_texture", shape_tex)
	_mat.set_shader_parameter("shape_tiling", 20.0)
	_mat.set_shader_parameter("shape_rotation", 45.0)
	_mat.set_shader_parameter("shape_scroll", Vector2(0.0, 0.0))
	_mat.set_shader_parameter("shape_feathering", 0.04)
	_mat.set_shader_parameter("shape_treshold", 1.0)

	curtain.material = _mat
	curtain.visible = false


func _sync_resolution() -> void:
	if _mat != null and get_viewport() != null:
		_mat.set_shader_parameter("node_resolution", get_viewport().get_visible_rect().size)


func change_scene(scene_path: String, duration: float = 0.55) -> void:
	if _is_busy:
		return
	_is_busy = true
	await wipe_in(duration)
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await wipe_out(duration)
	_is_busy = false


func play_demo_wipe(duration: float = 0.55) -> void:
	if _is_busy:
		return
	_is_busy = true
	await wipe_in(duration)
	await get_tree().create_timer(0.15).timeout
	await wipe_out(duration)
	_is_busy = false


func wipe_in(duration: float = 0.55) -> void:
	if _mat == null:
		return
	_sync_resolution()
	curtain.visible = true
	var tw: Tween = create_tween()
	tw.tween_method(_set_factor, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func wipe_out(duration: float = 0.55) -> void:
	if _mat == null:
		return
	_sync_resolution()
	var tw: Tween = create_tween()
	tw.tween_method(_set_factor, 1.0, 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	curtain.visible = false


func _set_factor(val: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("factor", val)
