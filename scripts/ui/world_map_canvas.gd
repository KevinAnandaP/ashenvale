class_name WorldMapCanvas
extends Control
## Reusable stylized fantasy cartography renderer powering BOTH:
## - The live top-right HUD Minimap (is_minimap = true, hero-centered zoomed view + edge beacons)
## - The interactive full-screen [M] World Map (is_minimap = false, pan/zoom, biome labels, hover info, click waypoints)

signal minimap_clicked()
signal waypoint_changed(active: bool, world_pos: Vector2)
signal hover_info_changed(title: String, detail: String, world_pos: Vector2, dist_m: float)

@export var is_minimap: bool = true
@export var minimap_world_span: float = 250.0 # Meters visible across minimap width

var _map_tex: Texture2D = null
var _world_size: float = 2560.0
var _markers: Array[Dictionary] = []

var _player_pos := Vector2.ZERO
var _player_facing_yaw: float = 0.0 # rig_pivot.rotation.y (0 faces -Z North)
var _camera_yaw: float = 0.0        # camera_pivot.rotation.y (0 looks -Z North)

var _has_waypoint: bool = false
var _waypoint_pos := Vector2.ZERO

# Full-map pan & zoom state
var _zoom: float = 1.0
var _view_center_world := Vector2.ZERO
var _is_dragging: bool = false
var _drag_moved: bool = false
var _drag_start_mouse := Vector2.ZERO
var _drag_start_center := Vector2.ZERO
var _hovered_marker_idx: int = -1
var _last_mouse_local := Vector2(-9999.0, -9999.0)
var _pad_cursor_world := Vector2.ZERO
var _pad_cursor_active: bool = false
var _selected_landmark_idx: int = -1


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


## Bakes a crisp topographic relief map of the entire StylizedTerrain once on world startup.
static func bake_terrain_map_texture(terrain: StylizedTerrain, resolution: int = 256) -> ImageTexture:
	var img: Image = Image.create_empty(resolution, resolution, false, Image.FORMAT_RGBA8)
	if terrain == null:
		img.fill(Color(0.24, 0.38, 0.22))
		return ImageTexture.create_from_image(img)

	var wsize: float = terrain.terrain_size.x
	var half: float = wsize * 0.5
	var sun_dir := Vector3(-0.55, 0.72, -0.42).normalized()

	var col_emerald := Color(0.26, 0.52, 0.21)
	var col_autumn := Color(0.74, 0.49, 0.18)
	var col_desert := Color(0.80, 0.65, 0.38)
	var col_grove := Color(0.16, 0.28, 0.25)
	var col_road := Color(0.76, 0.64, 0.44)
	var col_rock := Color(0.42, 0.43, 0.42)
	var col_desert_rock := Color(0.68, 0.46, 0.24)
	var col_peak := Color(0.72, 0.75, 0.80)

	# Precompute heights once into a padded (res+2)x(res+2) buffer so normals need ZERO extra get_height() calls (5x faster bake!)
	var grid_w: int = resolution + 2
	var step_m: float = wsize / float(resolution)
	var two_step: float = step_m * 2.0
	var heights := PackedFloat32Array()
	heights.resize(grid_w * grid_w)
	for gy in grid_w:
		var wz_g: float = -half + (float(gy) - 0.5) * step_m
		var row_off: int = gy * grid_w
		for gx in grid_w:
			var wx_g: float = -half + (float(gx) - 0.5) * step_m
			heights[row_off + gx] = terrain.get_height(wx_g, wz_g)

	for py in resolution:
		var vz: float = (float(py) + 0.5) / float(resolution)
		var wz: float = -half + vz * wsize
		var row_c: int = (py + 1) * grid_w
		var row_u: int = py * grid_w
		var row_d: int = (py + 2) * grid_w
		for px in resolution:
			var vx: float = (float(px) + 0.5) / float(resolution)
			var wx: float = -half + vx * wsize
			var gxi: int = px + 1

			var h: float = heights[row_c + gxi]
			var h_l: float = heights[row_c + gxi - 1]
			var h_r: float = heights[row_c + gxi + 1]
			var h_u: float = heights[row_u + gxi]
			var h_d: float = heights[row_d + gxi]
			var nrm := Vector3(h_l - h_r, two_step, h_u - h_d).normalized()
			var w: Color = terrain.get_biome_weights(wx, wz)

			# Base biome color
			var base_c: Color = col_emerald
			# Twisted Grove in north (-z), scaled cleanly to 2,560m open world
			var grove_z: float = clampf((-wz - 200.0) / 140.0, 0.0, 1.0)
			var grove_x: float = 1.0 - clampf((absf(wx) - 340.0) / 180.0, 0.0, 1.0)
			var grove_w: float = grove_z * grove_x
			base_c = base_c.lerp(col_grove, grove_w)
			base_c = base_c.lerp(col_autumn, clampf(w.g, 0.0, 1.0))
			base_c = base_c.lerp(col_desert, clampf(w.b, 0.0, 1.0))

			# Multi-route Organic Roads & central outpost / hamlet squares (5.5m road width for crisp cartography!)
			var road_w: float = maxf(clampf(w.r, 0.0, 1.0), terrain.get_trail_mask(wx, wz, 5.5))
			if Vector2(wx, wz).length() < 22.0:
				road_w = maxf(road_w, 0.88)
			base_c = base_c.lerp(col_road, road_w * 0.88)

			# Steep cliff slopes & towering mountain rim peaks
			var slope: float = 1.0 - clampf(nrm.y, 0.0, 1.0)
			var rock_w: float = clampf((slope - 0.14) / 0.22, 0.0, 1.0)
			var r_col: Color = col_rock.lerp(col_desert_rock, clampf(w.b, 0.0, 1.0))
			if h > 22.0:
				var pk_w: float = clampf((h - 22.0) / 34.0, 0.0, 0.72)
				r_col = r_col.lerp(col_peak, pk_w)
				rock_w = maxf(rock_w, pk_w * 0.85)
			base_c = base_c.lerp(r_col, rock_w)

			# Directional hillshade relief + gentle topographic contour rings every 7.5m
			var shade: float = clampf(nrm.dot(sun_dir) * 0.55 + 0.55, 0.52, 1.24)
			var contour_dist: float = absf(fposmod(h + 100.0, 7.5) - 3.75)
			var contour_line: float = 0.90 if contour_dist > 3.55 else 1.0

			# Subtle antique parchment warmth & outer map border vignette
			var edge_d: float = maxf(absf(vx - 0.5), absf(vz - 0.5)) * 2.0
			var vig: float = lerpf(1.0, 0.62, clampf((edge_d - 0.82) / 0.18, 0.0, 1.0))
			var final_c := Color(
				clampf(base_c.r * shade * contour_line * vig, 0.0, 1.0),
				clampf(base_c.g * shade * contour_line * vig, 0.0, 1.0),
				clampf(base_c.b * shade * contour_line * vig, 0.0, 1.0),
				1.0
			)
			img.set_pixel(px, py, final_c)

	return ImageTexture.create_from_image(img)


func setup_map(map_tex: Texture2D, world_size: float, markers: Array[Dictionary]) -> void:
	_map_tex = map_tex
	_world_size = maxf(64.0, world_size)
	_markers = markers
	queue_redraw()


func update_player(world_pos: Vector3, facing_yaw: float, camera_yaw: float) -> void:
	var new_pos := Vector2(world_pos.x, world_pos.z)
	if new_pos.distance_squared_to(_player_pos) < 0.025 and absf(angle_difference(_player_facing_yaw, facing_yaw)) < 0.015 and absf(angle_difference(_camera_yaw, camera_yaw)) < 0.015:
		return
	_player_pos = new_pos
	_player_facing_yaw = facing_yaw
	_camera_yaw = camera_yaw
	queue_redraw()


func set_waypoint(active: bool, world_pos: Vector2) -> void:
	_has_waypoint = active
	_waypoint_pos = world_pos
	queue_redraw()


func mark_boss_cleared(boss_id: String) -> void:
	var dirty: bool = false
	for mk in _markers:
		if str(mk.get("boss_id", "")) == boss_id:
			mk["kind"] = "boss_cleared"
			mk["subtitle"] = "Vanquished — Approach Shrine for Rematch"
			dirty = true
	if dirty:
		queue_redraw()


func center_on_player() -> void:
	_view_center_world = _player_pos
	_pad_cursor_world = _player_pos
	_clamp_view_center()
	if _pad_cursor_active:
		_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func reset_full_view() -> void:
	_zoom = 1.0
	_view_center_world = Vector2.ZERO
	_pad_cursor_world = Vector2.ZERO
	if _pad_cursor_active:
		_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func adjust_zoom(delta_zoom: float) -> void:
	_zoom = clampf(_zoom + delta_zoom, 1.0, 6.5)
	if _pad_cursor_active:
		_view_center_world = _pad_cursor_world
	_clamp_view_center()
	if _pad_cursor_active:
		_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func get_zoom() -> float:
	return _zoom


## Activates the Xbox / Gamepad Cartographer Reticle on the full World Map.
func activate_gamepad_cursor(start_on_hero: bool = true) -> void:
	_pad_cursor_active = true
	if start_on_hero:
		_pad_cursor_world = _player_pos
		if _zoom > 1.01:
			_view_center_world = _player_pos
			_clamp_view_center()
	_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func move_pad_cursor(stick_vec: Vector2, delta: float) -> void:
	if is_minimap:
		return
	_pad_cursor_active = true
	var speed: float = ((_world_size * 0.36) / maxf(1.0, _zoom))
	_pad_cursor_world += stick_vec * speed * delta
	var lim: float = _world_size * 0.47
	_pad_cursor_world.x = clampf(_pad_cursor_world.x, -lim, lim)
	_pad_cursor_world.y = clampf(_pad_cursor_world.y, -lim, lim)
	if _zoom > 1.01:
		_view_center_world = _view_center_world.lerp(_pad_cursor_world, clampf(delta * 10.0, 0.0, 1.0))
		_clamp_view_center()
	_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func place_waypoint_at_cursor() -> void:
	if is_minimap:
		return
	var target_wp: Vector2 = _pad_cursor_world
	if _hovered_marker_idx >= 0 and _hovered_marker_idx < _markers.size():
		var mk: Dictionary = _markers[_hovered_marker_idx]
		target_wp = mk.get("pos", target_wp) as Vector2
	var lim: float = _world_size * 0.47
	target_wp.x = clampf(target_wp.x, -lim, lim)
	target_wp.y = clampf(target_wp.y, -lim, lim)
	_has_waypoint = true
	_waypoint_pos = target_wp
	waypoint_changed.emit(true, _waypoint_pos)
	queue_redraw()


func clear_waypoint() -> void:
	if _has_waypoint:
		_has_waypoint = false
		waypoint_changed.emit(false, Vector2.ZERO)
		queue_redraw()


func cycle_landmark(step: int) -> void:
	if is_minimap or _markers.is_empty():
		return
	var major: Array[int] = []
	for i in _markers.size():
		if str(_markers[i].get("kind", "")) != "npc":
			major.append(i)
	if major.is_empty():
		return
	var pos_in_major: int = major.find(_selected_landmark_idx)
	if pos_in_major == -1:
		pos_in_major = 0 if step >= 0 else (major.size() - 1)
	else:
		pos_in_major = (pos_in_major + step + major.size()) % major.size()
	_selected_landmark_idx = major[pos_in_major]
	var mk: Dictionary = _markers[_selected_landmark_idx]
	var mpos: Vector2 = mk.get("pos", Vector2.ZERO) as Vector2
	_pad_cursor_active = true
	_pad_cursor_world = mpos
	if _zoom < 1.35:
		_zoom = 1.65
	_view_center_world = mpos
	_clamp_view_center()
	_update_hover(_world_to_screen(_pad_cursor_world))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_minimap:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				minimap_clicked.emit()
				accept_event()
		return

	# Full interactive World Map controls
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			adjust_zoom(0.28)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			adjust_zoom(-0.28)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _has_waypoint:
				_has_waypoint = false
				waypoint_changed.emit(false, Vector2.ZERO)
				queue_redraw()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_moved = false
				_drag_start_mouse = mb.position
				_drag_start_center = _view_center_world
			else:
				if _is_dragging and not _drag_moved:
					# Quick click -> set custom waypoint at exact world position (or snap to hovered landmark!)
					var target_wp: Vector2 = _screen_to_world(mb.position)
					if _hovered_marker_idx >= 0 and _hovered_marker_idx < _markers.size():
						var mk: Dictionary = _markers[_hovered_marker_idx]
						target_wp = mk.get("pos", target_wp) as Vector2
					var lim: float = _world_size * 0.47
					target_wp.x = clampf(target_wp.x, -lim, lim)
					target_wp.y = clampf(target_wp.y, -lim, lim)
					_has_waypoint = true
					_waypoint_pos = target_wp
					waypoint_changed.emit(true, _waypoint_pos)
					queue_redraw()
				_is_dragging = false
			accept_event()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_pad_cursor_active = false
		_last_mouse_local = mm.position
		if _is_dragging:
			var delta_px: Vector2 = mm.position - _drag_start_mouse
			if delta_px.length() > 5.0:
				_drag_moved = true
			if _drag_moved:
				var map_rect: Rect2 = _get_full_map_rect()
				var world_span: float = _world_size / _zoom
				var world_per_px: float = world_span / maxf(1.0, map_rect.size.x)
				_view_center_world = _drag_start_center - delta_px * world_per_px
				_clamp_view_center()
				queue_redraw()
		else:
			_update_hover(mm.position)


func _clamp_view_center() -> void:
	var max_offset: float = maxf(0.0, (_world_size * 0.5) * (1.0 - 1.0 / _zoom))
	_view_center_world.x = clampf(_view_center_world.x, -max_offset, max_offset)
	_view_center_world.y = clampf(_view_center_world.y, -max_offset, max_offset)


func _get_full_map_rect() -> Rect2:
	var side: float = minf(size.x, size.y)
	var ox: float = (size.x - side) * 0.5
	var oy: float = (size.y - side) * 0.5
	return Rect2(ox, oy, side, side)


func _world_to_screen(wpos: Vector2) -> Vector2:
	if is_minimap:
		var rel: Vector2 = (wpos - _player_pos) / minimap_world_span
		return size * 0.5 + rel * size
	var r: Rect2 = _get_full_map_rect()
	var span: float = _world_size / _zoom
	var rel: Vector2 = (wpos - _view_center_world) / span
	return r.get_center() + rel * r.size


func _screen_to_world(spos: Vector2) -> Vector2:
	var r: Rect2 = _get_full_map_rect()
	var span: float = _world_size / _zoom
	var rel: Vector2 = (spos - r.get_center()) / maxf(1.0, r.size.x)
	return _view_center_world + rel * span


func _update_hover(mouse_pos: Vector2) -> void:
	var prev_idx: int = _hovered_marker_idx
	_hovered_marker_idx = -1
	var best_d: float = 18.0
	for i in _markers.size():
		var mk: Dictionary = _markers[i]
		var mp: Vector2 = _world_to_screen(mk.get("pos", Vector2.ZERO) as Vector2)
		var d: float = mp.distance_to(mouse_pos)
		if d < best_d:
			best_d = d
			_hovered_marker_idx = i

	if _hovered_marker_idx >= 0:
		var mk: Dictionary = _markers[_hovered_marker_idx]
		var mpos: Vector2 = mk.get("pos", Vector2.ZERO) as Vector2
		hover_info_changed.emit(
			str(mk.get("name", "Landmark")),
			str(mk.get("subtitle", "")),
			mpos,
			_player_pos.distance_to(mpos)
		)
	else:
		var r: Rect2 = _get_full_map_rect()
		if r.has_point(mouse_pos):
			var wpos: Vector2 = _screen_to_world(mouse_pos)
			var hint_str: String = "A: Set Waypoint  |  X: Clear  |  D-Pad: Landmarks" if _pad_cursor_active else "Left-click: Set Waypoint  |  Right-click: Clear"
			hover_info_changed.emit(
				_biome_name_at(wpos),
				hint_str,
				wpos,
				_player_pos.distance_to(wpos)
			)

	if prev_idx != _hovered_marker_idx:
		queue_redraw()


func _biome_name_at(wpos: Vector2) -> String:
	if wpos.length() < 34.0:
		return "Ashenvale Outpost"
	elif wpos.y < -240.0 and absf(wpos.x) < 460.0:
		return "Shadowed Twisted Grove"
	elif wpos.x > 250.0:
		return "Amber Autumn Ridge"
	elif wpos.x < -250.0:
		return "Sunbleached Badlands"
	return "Emerald Pine Glade"


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return

	if is_minimap:
		_draw_minimap()
	else:
		_draw_full_map()


func _draw_minimap() -> void:
	# Background fill (for when player walks near the world border rim)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.10, 0.12, 1.0), true)

	# 1. Draw zoomed slice of terrain relief texture centered on player
	if _map_tex != null:
		var half: float = _world_size * 0.5
		var world_tl_screen: Vector2 = _world_to_screen(Vector2(-half, -half))
		var world_br_screen: Vector2 = _world_to_screen(Vector2(half, half))
		var full_tex_rect := Rect2(world_tl_screen, world_br_screen - world_tl_screen)
		draw_texture_rect(_map_tex, full_tex_rect, false)

	# Subtle tactical distance rings
	var center: Vector2 = size * 0.5
	draw_arc(center, size.x * 0.25, 0.0, TAU, 32, Color(0.95, 0.88, 0.65, 0.14), 1.0, true)
	draw_arc(center, size.x * 0.44, 0.0, TAU, 40, Color(0.95, 0.88, 0.65, 0.18), 1.0, true)

	# 2. Draw camera look cone
	_draw_camera_cone(center, 44.0)

	# 3. Draw nearby landmarks & NPCs (clamp Outpost & Custom Waypoint to edge!)
	var margin_rect := Rect2(Vector2(11.0, 11.0), size - Vector2(22.0, 22.0))
	for mk in _markers:
		var kind: String = str(mk.get("kind", "ruin"))
		var mpos: Vector2 = mk.get("pos", Vector2.ZERO) as Vector2
		var spos: Vector2 = _world_to_screen(mpos)
		var in_view: bool = margin_rect.has_point(spos)
		if in_view:
			_draw_marker_icon(spos, kind, false, 0.85)
		elif kind == "outpost":
			# Always keep a subtle home-beacon clamped on the minimap edge!
			var dir: Vector2 = (spos - center).normalized()
			var edge_pos: Vector2 = center + dir * (minf(size.x, size.y) * 0.43)
			_draw_marker_icon(edge_pos, "outpost", false, 0.72)

	# 4. Draw Custom Waypoint (clamped to minimap border when far away!)
	if _has_waypoint:
		var wp_s: Vector2 = _world_to_screen(_waypoint_pos)
		if margin_rect.has_point(wp_s):
			_draw_waypoint_icon(wp_s, 0.95)
		else:
			var dir: Vector2 = (wp_s - center).normalized()
			var edge_pos: Vector2 = center + dir * (minf(size.x, size.y) * 0.43)
			_draw_waypoint_icon(edge_pos, 0.82)

	# 5. Draw Player facing arrow at center
	_draw_player_arrow(center, 8.5)

	# 6. Cardinal compass letters (N / E / S / W)
	var font: Font = get_theme_default_font()
	if font != null:
		_draw_cardinal_badge(font, Vector2(center.x, 14.0), "N", Color(1.0, 0.86, 0.42))
		_draw_cardinal_badge(font, Vector2(center.x, size.y - 5.0), "S", Color(0.84, 0.82, 0.76, 0.85))
		_draw_cardinal_badge(font, Vector2(size.x - 11.0, center.y + 4.0), "E", Color(0.84, 0.82, 0.76, 0.85))
		_draw_cardinal_badge(font, Vector2(11.0, center.y + 4.0), "W", Color(0.84, 0.82, 0.76, 0.85))

	# Crisp inner bronze border highlight
	draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), Color(0.76, 0.60, 0.32, 0.78), false, 2.0)


func _draw_full_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.09, 1.0), true)

	var r: Rect2 = _get_full_map_rect()
	var half: float = _world_size * 0.5

	# 1. Draw panned & zoomed relief map texture
	if _map_tex != null:
		var world_tl: Vector2 = _world_to_screen(Vector2(-half, -half))
		var world_br: Vector2 = _world_to_screen(Vector2(half, half))
		draw_texture_rect(_map_tex, Rect2(world_tl, world_br - world_tl), false)

	# 2. Subtle cartographic coordinate grid lines every 320m across the 2,560m kingdom
	var grid_col := Color(0.95, 0.88, 0.68, 0.10)
	for g in range(-960, 1280, 320):
		var p1: Vector2 = _world_to_screen(Vector2(float(g), -half))
		var p2: Vector2 = _world_to_screen(Vector2(float(g), half))
		draw_line(p1, p2, grid_col, 1.0)
		var q1: Vector2 = _world_to_screen(Vector2(-half, float(g)))
		var q2: Vector2 = _world_to_screen(Vector2(half, float(g)))
		draw_line(q1, q2, grid_col, 1.0)

	# 3. Biome Region Labels directly on the 2,560m map
	var font: Font = get_theme_default_font()
	if font != null:
		_draw_region_label(font, _world_to_screen(Vector2(0.0, 440.0)), "EMERALD PINE GLADE", Color(0.82, 0.98, 0.72, 0.88))
		_draw_region_label(font, _world_to_screen(Vector2(660.0, 220.0)), "AMBER AUTUMN RIDGE", Color(1.0, 0.84, 0.52, 0.90))
		_draw_region_label(font, _world_to_screen(Vector2(-660.0, 220.0)), "SUNBLEACHED BADLANDS", Color(1.0, 0.88, 0.62, 0.90))
		_draw_region_label(font, _world_to_screen(Vector2(0.0, -610.0)), "SHADOWED TWISTED GROVE", Color(0.78, 0.76, 0.98, 0.92))

	# 4. Draw landmarks & NPCs
	for i in _markers.size():
		var mk: Dictionary = _markers[i]
		var kind: String = str(mk.get("kind", "ruin"))
		var mpos: Vector2 = mk.get("pos", Vector2.ZERO) as Vector2
		var spos: Vector2 = _world_to_screen(mpos)
		var is_hov: bool = (i == _hovered_marker_idx)
		_draw_marker_icon(spos, kind, is_hov, 1.15)
		var is_major_label: bool = (kind == "outpost" or kind == "village" or kind == "boss" or kind == "boss_cleared")
		var show_label: bool = is_hov or (is_major_label and _zoom >= 0.95) or (kind != "npc" and _zoom >= 1.32) or (kind == "npc" and _zoom >= 2.2)
		if font != null and show_label:
			var lbl: String = str(mk.get("name", ""))
			var fsize: int = 14 if is_hov else (12 if is_major_label else 11)
			var col: Color = Color(1.0, 0.92, 0.56) if is_hov else Color(0.95, 0.92, 0.84, 0.92)
			_draw_outlined_text(font, spos + Vector2(0.0, -14.0), lbl, fsize, col)

	# 5. Draw Custom Waypoint + dotted navigation line from Hero
	var p_screen: Vector2 = _world_to_screen(_player_pos)
	if _has_waypoint:
		var wp_s: Vector2 = _world_to_screen(_waypoint_pos)
		draw_dashed_line(p_screen, wp_s, Color(1.0, 0.84, 0.28, 0.65), 2.0, 7.0)
		_draw_waypoint_icon(wp_s, 1.2)
		if font != null:
			var dist_m: int = int(round(_player_pos.distance_to(_waypoint_pos)))
			_draw_outlined_text(font, wp_s + Vector2(0.0, -17.0), "Waypoint (%dm)" % dist_m, 13, Color(1.0, 0.88, 0.36))

	# 6. Draw Hero camera cone & direction arrow
	_draw_camera_cone(p_screen, 52.0)
	_draw_player_arrow(p_screen, 10.5)

	# 6b. Draw Xbox / Gamepad Cartographer Cursor Reticle
	if _pad_cursor_active:
		var cpos: Vector2 = _world_to_screen(_pad_cursor_world)
		var locked_on_poi: bool = (_hovered_marker_idx >= 0)
		var r_col: Color = Color(1.0, 0.94, 0.42, 0.98) if locked_on_poi else Color(0.96, 0.94, 0.86, 0.92)
		var rad: float = 15.0 if locked_on_poi else 12.0
		draw_arc(cpos, rad, 0.0, TAU, 28, Color(0.08, 0.06, 0.04, 0.85), 3.6, true)
		draw_arc(cpos, rad, 0.0, TAU, 28, r_col, 2.0, true)
		for dir_v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(cpos + dir_v * (rad - 3.0), cpos + dir_v * (rad + 6.0), r_col, 2.0)
		draw_circle(cpos, 2.6, r_col)

	# 7. Crisp bronze frame around map viewport
	draw_rect(r, Color(0.78, 0.62, 0.34, 0.88), false, 2.5)
	if font != null:
		_draw_cardinal_badge(font, Vector2(r.get_center().x, r.position.y + 18.0), "N", Color(1.0, 0.86, 0.42))
		_draw_cardinal_badge(font, Vector2(r.get_center().x, r.end.y - 8.0), "S", Color(0.86, 0.84, 0.78))
		_draw_cardinal_badge(font, Vector2(r.end.x - 14.0, r.get_center().y + 5.0), "E", Color(0.86, 0.84, 0.78))
		_draw_cardinal_badge(font, Vector2(r.position.x + 14.0, r.get_center().y + 5.0), "W", Color(0.86, 0.84, 0.78))


func _draw_camera_cone(origin: Vector2, radius: float) -> void:
	# Camera forward in 3D is (-sin(yaw), 0, -cos(yaw)); on top-down map +X right, +Z down => (-sin(yaw), -cos(yaw))
	var fwd := Vector2(-sin(_camera_yaw), -cos(_camera_yaw)).normalized()
	var base_ang: float = fwd.angle()
	var half_fov: float = deg_to_rad(28.0)
	var pts := PackedVector2Array([origin])
	for s in 9:
		var a: float = base_ang - half_fov + (float(s) / 8.0) * (half_fov * 2.0)
		pts.append(origin + Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(pts, Color(1.0, 0.95, 0.70, 0.14))


func _draw_player_arrow(pos: Vector2, rad: float) -> void:
	# Character forward in 3D is (-sin(facing_yaw), 0, -cos(facing_yaw))
	var fwd := Vector2(-sin(_player_facing_yaw), -cos(_player_facing_yaw)).normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var tip: Vector2 = pos + fwd * (rad * 1.25)
	var left_wing: Vector2 = pos - fwd * (rad * 0.75) - right * (rad * 0.75)
	var notch: Vector2 = pos - fwd * (rad * 0.32)
	var right_wing: Vector2 = pos - fwd * (rad * 0.75) + right * (rad * 0.75)
	var poly := PackedVector2Array([tip, right_wing, notch, left_wing])
	var outline := PackedVector2Array([tip, right_wing, notch, left_wing, tip])
	draw_colored_polygon(poly, Color(1.0, 0.94, 0.42, 1.0))
	draw_polyline(outline, Color(0.10, 0.07, 0.04, 1.0), 1.8, true)


func _draw_marker_icon(pos: Vector2, kind: String, hovered: bool, sc: float) -> void:
	var r: float = (8.5 if hovered else 6.8) * sc
	if hovered:
		draw_arc(pos, r + 4.5, 0.0, TAU, 24, Color(1.0, 0.92, 0.46, 0.9), 2.0, true)

	match kind:
		"outpost":
			# Golden shield/citadel diamond
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -r * 1.15),
				pos + Vector2(r, -r * 0.15),
				pos + Vector2(0.0, r * 1.15),
				pos + Vector2(-r, -r * 0.15),
			])
			draw_colored_polygon(pts, Color(0.99, 0.82, 0.28))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.14, 0.08, 0.03), 1.8, true)
		"boss":
			# Crimson sanctuary star-diamond
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -r * 1.25),
				pos + Vector2(r * 1.15, 0.0),
				pos + Vector2(0.0, r * 1.25),
				pos + Vector2(-r * 1.15, 0.0),
			])
			draw_colored_polygon(pts, Color(0.92, 0.20, 0.24))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.15, 0.03, 0.04), 2.0, true)
			draw_circle(pos, r * 0.32, Color(1.0, 0.82, 0.35))
		"boss_cleared":
			# Emerald-gold cleared sanctuary star (optional shrine rematch!)
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -r * 1.18),
				pos + Vector2(r * 1.08, 0.0),
				pos + Vector2(0.0, r * 1.18),
				pos + Vector2(-r * 1.08, 0.0),
			])
			draw_colored_polygon(pts, Color(0.26, 0.84, 0.44))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.06, 0.16, 0.08), 1.8, true)
			draw_circle(pos, r * 0.30, Color(1.0, 0.92, 0.48))
		"village":
			# Warm emerald-gold frontier hamlet house pentagon
			var vpts := PackedVector2Array([
				pos + Vector2(0.0, -r * 1.15),
				pos + Vector2(r * 0.95, -r * 0.25),
				pos + Vector2(r * 0.78, r * 0.95),
				pos + Vector2(-r * 0.78, r * 0.95),
				pos + Vector2(-r * 0.95, -r * 0.25),
			])
			draw_colored_polygon(vpts, Color(0.42, 0.92, 0.54))
			vpts.append(vpts[0])
			draw_polyline(vpts, Color(0.08, 0.16, 0.08), 1.8, true)
		"tower":
			# Amber watchtower square
			var sq := Rect2(pos - Vector2(r * 0.78, r * 0.78), Vector2(r * 1.56, r * 1.56))
			draw_rect(sq, Color(0.96, 0.62, 0.22), true)
			draw_rect(sq, Color(0.14, 0.08, 0.03), false, 1.8)
		"npc":
			# Friendly emerald-cyan villager dot
			var nr: float = 4.2 * sc
			draw_circle(pos, nr + 1.2, Color(0.06, 0.12, 0.10))
			draw_circle(pos, nr, Color(0.38, 0.94, 0.76))
		_:
			# Ancient Ruins / Caravan stone triangle
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -r * 1.05),
				pos + Vector2(r * 0.95, r * 0.85),
				pos + Vector2(-r * 0.95, r * 0.85),
			])
			draw_colored_polygon(pts, Color(0.76, 0.84, 0.92))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.10, 0.12, 0.16), 1.7, true)


func _draw_waypoint_icon(pos: Vector2, sc: float) -> void:
	var r: float = 7.5 * sc
	draw_arc(pos, r + 3.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.26, 0.85), 2.0, true)
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -r * 1.2),
		pos + Vector2(r * 0.75, 0.0),
		pos + Vector2(0.0, r * 1.2),
		pos + Vector2(-r * 0.75, 0.0),
	])
	draw_colored_polygon(pts, Color(1.0, 0.82, 0.18))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.18, 0.10, 0.02), 1.6, true)


func _draw_region_label(font: Font, pos: Vector2, text: String, col: Color) -> void:
	_draw_outlined_text(font, pos, text, 15, col)


func _draw_cardinal_badge(font: Font, pos: Vector2, text: String, col: Color) -> void:
	_draw_outlined_text(font, pos, text, 14, col)


func _draw_outlined_text(font: Font, center_pos: Vector2, text: String, fsize: int, col: Color) -> void:
	if text.is_empty():
		return
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var draw_pos := Vector2(center_pos.x - sz.x * 0.5, center_pos.y)
	draw_string(font, draw_pos + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.04, 0.03, 0.02, 0.92))
	draw_string(font, draw_pos + Vector2(-1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.04, 0.03, 0.02, 0.92))
	draw_string(font, draw_pos + Vector2(0.0, -1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.04, 0.03, 0.02, 0.92))
	draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
