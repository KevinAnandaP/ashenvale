class_name UIThemeFactory
extends RefCounted
## Builds and caches the cohesive Ashenvale medieval pixel UI Theme
## using Alagard font (alagard.ttf) and 9-sliced sprites from Pixel UI Pack 3 (00.png & 01.png).

const FONT_PATH := "res://assets/fonts/alagard.ttf"
const UI_SHEET_00 := "res://assets/ui/pixel_ui/00.png"
const UI_SHEET_01 := "res://assets/ui/pixel_ui/01.png"
const UI_SHEET_04 := "res://assets/ui/pixel_ui/04.png"

static var _cached_theme: Theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var theme := Theme.new()
	var font: FontFile = load(FONT_PATH) as FontFile
	if font != null:
		theme.default_font = font
		theme.default_font_size = 20

	var tex_00: Texture2D = load(UI_SHEET_00) as Texture2D

	# --- Labels ---
	theme.set_color("font_color", "Label", Color(0.95, 0.91, 0.82, 1.0))
	theme.set_color("font_outline_color", "Label", Color(0.06, 0.05, 0.07, 0.95))
	theme.set_constant("outline_size", "Label", 4)
	theme.set_color("font_shadow_color", "Label", Color(0.03, 0.02, 0.04, 0.75))
	theme.set_constant("shadow_offset_x", "Label", 2)
	theme.set_constant("shadow_offset_y", "Label", 2)

	# --- Buttons (9-sliced Pixel UI Pack 3: Steel normal, Bronze hover, Slate pressed) ---
	if tex_00 != null:
		var btn_normal: StyleBoxTexture = _make_9slice(tex_00, Rect2(0, 85, 48, 22), 8, 8, 8, 8, 22, 12, 22, 12)
		var btn_hover: StyleBoxTexture = _make_9slice(tex_00, Rect2(128, 85, 48, 22), 8, 8, 8, 8, 22, 12, 22, 12)
		var btn_focus: StyleBoxTexture = _make_9slice(tex_00, Rect2(128, 85, 48, 22), 8, 8, 8, 8, 22, 12, 22, 12)
		btn_focus.modulate_color = Color(1.24, 1.15, 0.84, 1.0)
		var btn_pressed: StyleBoxTexture = _make_9slice(tex_00, Rect2(64, 85, 48, 22), 8, 8, 8, 8, 22, 13, 22, 11)
		var btn_disabled: StyleBoxTexture = _make_9slice(tex_00, Rect2(64, 85, 48, 22), 8, 8, 8, 8, 22, 12, 22, 12)
		btn_disabled.modulate_color = Color(0.55, 0.55, 0.58, 0.75)

		theme.set_stylebox("normal", "Button", btn_normal)
		theme.set_stylebox("hover", "Button", btn_hover)
		theme.set_stylebox("focus", "Button", btn_focus)
		theme.set_stylebox("pressed", "Button", btn_pressed)
		theme.set_stylebox("disabled", "Button", btn_disabled)

		# --- PanelContainer (Dark slate/bronze medieval frame) ---
		var panel_bg: StyleBoxTexture = _make_9slice(tex_00, Rect2(64, 85, 48, 22), 8, 8, 8, 8, 20, 18, 20, 18)
		panel_bg.modulate_color = Color(0.92, 0.90, 0.96, 0.95)
		theme.set_stylebox("panel", "PanelContainer", panel_bg)

		# --- HSlider (Pixel UI track, bronze fill, bright golden focus highlight, pixel grabber) ---
		var slider_bg: StyleBoxTexture = _make_9slice(tex_00, Rect2(68, 68, 38, 8), 4, 2, 4, 2, 0, 5, 0, 5)
		var slider_fill: StyleBoxTexture = _make_9slice(tex_00, Rect2(132, 68, 38, 8), 4, 2, 4, 2, 0, 5, 0, 5)
		var slider_fill_hl: StyleBoxTexture = _make_9slice(tex_00, Rect2(132, 68, 38, 8), 4, 2, 4, 2, 0, 5, 0, 5)
		slider_fill_hl.modulate_color = Color(1.38, 1.24, 0.78, 1.0)
		theme.set_stylebox("slider", "HSlider", slider_bg)
		theme.set_stylebox("grabber_area", "HSlider", slider_fill)
		theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill_hl)

		var grabber_tex: AtlasTexture = make_atlas(UI_SHEET_00, Rect2(51, 51, 10, 10))
		var grabber_hl: AtlasTexture = make_atlas(UI_SHEET_00, Rect2(179, 51, 10, 10))
		theme.set_icon("grabber", "HSlider", grabber_tex)
		theme.set_icon("grabber_highlight", "HSlider", grabber_hl)

	theme.set_color("font_color", "Button", Color(0.95, 0.91, 0.80, 1.0))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.94, 0.62, 1.0))
	theme.set_color("font_focus_color", "Button", Color(1.0, 0.94, 0.62, 1.0))
	theme.set_color("font_pressed_color", "Button", Color(0.88, 0.78, 0.56, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.54, 0.56, 0.75))
	theme.set_color("font_outline_color", "Button", Color(0.05, 0.04, 0.06, 0.95))
	theme.set_constant("outline_size", "Button", 4)
	theme.set_font_size("font_size", "Button", 22)

	# --- LineEdit (for Character Creator Hero Name in Milestone 2) ---
	var le_normal := StyleBoxFlat.new()
	le_normal.bg_color = Color(0.09, 0.09, 0.13, 0.92)
	le_normal.border_width_left = 2
	le_normal.border_width_top = 2
	le_normal.border_width_right = 2
	le_normal.border_width_bottom = 2
	le_normal.border_color = Color(0.62, 0.49, 0.28, 0.95)
	le_normal.content_margin_left = 12.0
	le_normal.content_margin_right = 12.0
	le_normal.content_margin_top = 8.0
	le_normal.content_margin_bottom = 8.0
	var le_focus: StyleBoxFlat = le_normal.duplicate() as StyleBoxFlat
	le_focus.border_color = Color(1.0, 0.88, 0.36, 1.0)
	theme.set_stylebox("normal", "LineEdit", le_normal)
	theme.set_stylebox("focus", "LineEdit", le_focus)
	theme.set_color("font_color", "LineEdit", Color(0.98, 0.94, 0.82, 1.0))

	_cached_theme = theme
	return _cached_theme


static func make_bronze_panel_style() -> StyleBoxTexture:
	var tex_00: Texture2D = load(UI_SHEET_00) as Texture2D
	if tex_00 == null:
		return StyleBoxTexture.new()
	return _make_9slice(tex_00, Rect2(128, 85, 48, 22), 8, 8, 8, 8, 24, 20, 24, 20)


## Sleek low-padding bronze frame for compact in-game HUD elements (Vitals, Compass, Controls).
static func make_compact_hud_panel_style() -> StyleBoxTexture:
	var tex_00: Texture2D = load(UI_SHEET_00) as Texture2D
	if tex_00 == null:
		return StyleBoxTexture.new()
	return _make_9slice(tex_00, Rect2(128, 85, 48, 22), 8, 8, 8, 8, 10, 8, 10, 8)


## Tight bronze frame dedicated to the fixed-size HUD Minimap.
static func make_minimap_frame_style() -> StyleBoxTexture:
	var tex_00: Texture2D = load(UI_SHEET_00) as Texture2D
	if tex_00 == null:
		return StyleBoxTexture.new()
	return _make_9slice(tex_00, Rect2(128, 85, 48, 22), 8, 8, 8, 8, 8, 8, 8, 8)


static func make_atlas(sheet_path: String, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(sheet_path) as Texture2D
	atlas.region = region
	return atlas


static func make_winged_crest_gold() -> AtlasTexture:
	return make_atlas(UI_SHEET_01, Rect2(78, 100, 82, 40))


static func make_pixel_heart() -> AtlasTexture:
	return make_atlas(UI_SHEET_00, Rect2(114, 114, 12, 11))


static func make_pixel_star() -> AtlasTexture:
	return make_atlas(UI_SHEET_00, Rect2(66, 114, 12, 12))


## Builds a pixel-crisp 9-sliced StyleBoxTexture for Pixel UI Pack 3 (04.png) status bar frames & fills.
static func make_pixel_bar_bg(bronze: bool = true) -> StyleBoxTexture:
	var tex_04: Texture2D = load(UI_SHEET_04) as Texture2D
	if tex_04 == null:
		return StyleBoxTexture.new()
	var rect: Rect2 = Rect2(6, 163, 38, 11) if bronze else Rect2(6, 131, 38, 11)
	var sb: StyleBoxTexture = _make_9slice(tex_04, rect, 7, 3, 7, 3, 4, 3, 4, 3)
	return sb


static func make_pixel_bar_fill(color_key: String) -> StyleBoxTexture:
	var tex_04: Texture2D = load(UI_SHEET_04) as Texture2D
	if tex_04 == null:
		return StyleBoxTexture.new()
	var rect := Rect2(57, 133, 32, 5) # red (HP)
	match color_key:
		"green", "stamina":
			rect = Rect2(57, 181, 32, 5)
		"blue", "mana":
			rect = Rect2(57, 149, 32, 5)
		"gold", "xp", "exhausted":
			rect = Rect2(57, 165, 32, 5)
	return _make_9slice(tex_04, rect, 3, 1, 3, 1, 0, 0, 0, 0)


static func _make_9slice(
	tex: Texture2D,
	region: Rect2,
	m_left: float,
	m_top: float,
	m_right: float,
	m_bottom: float,
	c_left: float,
	c_top: float,
	c_right: float,
	c_bottom: float
) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.region_rect = region
	sb.texture_margin_left = m_left
	sb.texture_margin_top = m_top
	sb.texture_margin_right = m_right
	sb.texture_margin_bottom = m_bottom
	sb.content_margin_left = c_left
	sb.content_margin_top = c_top
	sb.content_margin_right = c_right
	sb.content_margin_bottom = c_bottom
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


## Connects JDSherbert cursor hover, gamepad focus & select click SFX to every control inside root.
static func bind_button_sfx(root: Node) -> void:
	if root is BaseButton:
		var btn: BaseButton = root as BaseButton
		if not btn.mouse_entered.is_connected(_on_btn_hover):
			btn.mouse_entered.connect(_on_btn_hover.bind(btn))
		if not btn.focus_entered.is_connected(_on_btn_hover):
			btn.focus_entered.connect(_on_btn_hover.bind(btn))
		if not btn.pressed.is_connected(_on_btn_press):
			btn.pressed.connect(_on_btn_press.bind(btn))
	elif root is Slider:
		var sl: Slider = root as Slider
		if not sl.focus_entered.is_connected(_on_slider_focus):
			sl.focus_entered.connect(_on_slider_focus.bind(sl))
		if not sl.focus_exited.is_connected(_on_slider_unfocus):
			sl.focus_exited.connect(_on_slider_unfocus.bind(sl))
	for child in root.get_children():
		bind_button_sfx(child)


static func _on_slider_focus(sl: Slider) -> void:
	sl.modulate = Color(1.26, 1.18, 0.88, 1.0)
	var am: Node = sl.get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_ui", "cursor", -9.0, 1.08)


static func _on_slider_unfocus(sl: Slider) -> void:
	sl.modulate = Color.WHITE


static func _on_btn_hover(btn: BaseButton) -> void:
	if not btn.disabled:
		var am: Node = btn.get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_ui", "cursor", -9.0, 1.05)


static func _on_btn_press(btn: BaseButton) -> void:
	if not btn.disabled:
		var am: Node = btn.get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_ui", "select", -6.0, 1.0)
