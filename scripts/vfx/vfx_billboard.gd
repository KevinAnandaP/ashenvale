extends Sprite3D
class_name VfxBillboard
## Plays a 2D VFX spritesheet as a camera-facing 3D billboard, then frees itself.

var _fps: float = 24.0
var _total_frames: int = 1
var _timer: float = 0.0


static func spawn(
	parent: Node,
	world_pos: Vector3,
	texture_path: String,
	h_frames: int,
	v_frames: int,
	fps: float = 24.0,
	pixel_size_val: float = 0.008,
	tint: Color = Color.WHITE
) -> VfxBillboard:
	if not ResourceLoader.exists(texture_path):
		return null
	var tex := load(texture_path) as Texture2D
	if tex == null:
		return null
	var vfx := VfxBillboard.new()
	vfx.texture = tex
	vfx.hframes = max(1, h_frames)
	vfx.vframes = max(1, v_frames)
	vfx.frame = 0
	vfx._total_frames = vfx.hframes * vfx.vframes
	vfx._fps = fps
	vfx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	vfx.shaded = false
	vfx.double_sided = true
	vfx.no_depth_test = false
	vfx.pixel_size = pixel_size_val
	vfx.modulate = tint
	parent.add_child(vfx)
	vfx.global_position = world_pos
	return vfx


## Auto-guesses a square/grid spritesheet layout from texture dimensions & frame size in filename if needed.
static func spawn_vfx_free(
	parent: Node,
	world_pos: Vector3,
	filename: String,
	frame_w: int,
	frame_h: int,
	scale_mult: float = 1.0,
	tint: Color = Color.WHITE,
	fps: float = 30.0
) -> VfxBillboard:
	var path := "res://assets/vfx/vfx_free/" + filename
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var cols := maxi(1, int(round(float(tex.get_width()) / float(frame_w))))
	var rows := maxi(1, int(round(float(tex.get_height()) / float(frame_h))))
	var psize := (2.2 / float(maxi(frame_w, frame_h))) * scale_mult
	return spawn(parent, world_pos, path, cols, rows, fps, psize, tint)


func _process(delta: float) -> void:
	_timer += delta * _fps
	var idx := int(_timer)
	if idx >= _total_frames:
		queue_free()
		return
	frame = idx
