class_name BillboardVFX
extends Node3D
## Reusable 3D Billboard Spritesheet VFX Player utilizing both VFX Free Pack
## and Super Pixel Effects spritesheets with optional dynamic OmniLight3D flash.

const PRESETS: Dictionary = {
	"slash_hit": {
		"path": "res://assets/vfx/vfx_free/Effect_SmallHit_1_532x528.png",
		"h": 6, "v": 5, "fps": 42.0, "px": 0.0028, "tint": Color(1.0, 0.94, 0.78),
		"light_color": Color(1.0, 0.85, 0.45), "light_energy": 1.6, "light_range": 4.5,
	},
	"heavy_hit": {
		"path": "res://assets/vfx/vfx_free/Effect_BigHit_1_557x553.png",
		"h": 6, "v": 5, "fps": 38.0, "px": 0.0038, "tint": Color(1.0, 0.82, 0.36),
		"light_color": Color(1.0, 0.72, 0.24), "light_energy": 2.6, "light_range": 6.5,
	},
	"parry_spark": {
		"path": "res://assets/vfx/super_pixel/Impacts/directional_impact_001/directional_impact_001_large_blue/spritesheet.png",
		"h": 7, "v": 1, "fps": 22.0, "px": 0.022, "tint": Color(1.0, 0.92, 0.48),
		"light_color": Color(1.0, 0.90, 0.45), "light_energy": 2.5, "light_range": 5.5,
	},
	"fire_burst": {
		"path": "res://assets/vfx/super_pixel/Explosions/epic_explosion_001/epic_explosion_001_large_orange/spritesheet.png",
		"h": 13, "v": 1, "fps": 26.0, "px": 0.024, "tint": Color(1.0, 0.88, 0.65),
		"light_color": Color(1.0, 0.48, 0.12), "light_energy": 3.8, "light_range": 9.0,
	},
	"explosion_big": {
		"path": "res://assets/vfx/vfx_free/Effect_Explosion_1_517x517.png",
		"h": 6, "v": 5, "fps": 36.0, "px": 0.0056, "tint": Color(1.0, 0.86, 0.64),
		"light_color": Color(1.0, 0.50, 0.14), "light_energy": 4.2, "light_range": 10.0,
	},
	"fire_flame": {
		"path": "res://assets/vfx/vfx_free/Effect_FastPixelFire_1_173x193.png",
		"h": 6, "v": 5, "fps": 34.0, "px": 0.0055, "tint": Color(1.0, 0.85, 0.55),
		"light_color": Color(1.0, 0.52, 0.14), "light_energy": 2.2, "light_range": 6.0,
	},
	"lightning_strike": {
		"path": "res://assets/vfx/super_pixel/Lightning/lightning_burst_001/lightning_burst_001_large_violet/spritesheet.png",
		"h": 8, "v": 1, "fps": 22.0, "px": 0.036, "tint": Color(0.70, 0.94, 1.0),
		"light_color": Color(0.42, 0.84, 1.0), "light_energy": 4.0, "light_range": 10.0,
	},
	"electric_shield": {
		"path": "res://assets/vfx/vfx_free/Effect_ElectricShield_1_265x265.png",
		"h": 6, "v": 5, "fps": 28.0, "px": 0.0092, "tint": Color(0.58, 0.92, 1.0, 0.88),
		"light_color": Color(0.36, 0.78, 1.0), "light_energy": 2.0, "light_range": 6.5,
	},
	"arcane_burst": {
		"path": "res://assets/vfx/vfx_free/Effect_TheVortex_1_427x431.png",
		"h": 6, "v": 5, "fps": 34.0, "px": 0.0046, "tint": Color(0.84, 0.62, 1.0),
		"light_color": Color(0.72, 0.44, 1.0), "light_energy": 2.8, "light_range": 7.5,
	},
	"heal_aura": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_attack_up_001/spell_attack_up_001_large_red/spritesheet.png",
		"h": 18, "v": 1, "fps": 24.0, "px": 0.018, "tint": Color(0.42, 1.0, 0.58),
		"light_color": Color(0.36, 0.96, 0.52), "light_energy": 2.4, "light_range": 6.0,
	},
	"loot_burst": {
		"path": "res://assets/vfx/super_pixel/Magic Bursts/directional_coin_burst_001/directional_coin_burst_001_large_yellow/spritesheet.png",
		"h": 31, "v": 1, "fps": 30.0, "px": 0.017, "tint": Color(1.0, 0.92, 0.52),
		"light_color": Color(1.0, 0.84, 0.30), "light_energy": 2.8, "light_range": 7.0,
	},
	"dummy_stars": {
		"path": "res://assets/vfx/vfx_free/Effect_PuffAndStars_1_120x109.png",
		"h": 7, "v": 6, "fps": 32.0, "px": 0.014, "tint": Color(1.0, 0.95, 0.72),
		"light_color": Color(1.0, 0.88, 0.42), "light_energy": 2.0, "light_range": 5.5,
	},
	# --- Staff-Specific & Grimoire Spell VFX ---
	"nature_burst": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_poison_001/spell_poison_001_large_green/spritesheet.png",
		"h": 17, "v": 1, "fps": 26.0, "px": 0.020, "tint": Color(0.55, 1.0, 0.62),
		"light_color": Color(0.32, 0.92, 0.44), "light_energy": 2.8, "light_range": 7.5,
	},
	"nature_tentacles": {
		"path": "res://assets/vfx/vfx_free/Effect_Tentacles_1_453x337.png",
		"h": 6, "v": 5, "fps": 30.0, "px": 0.0068, "tint": Color(0.42, 0.96, 0.46),
		"light_color": Color(0.28, 0.88, 0.36), "light_energy": 3.0, "light_range": 8.0,
	},
	"star_constellation": {
		"path": "res://assets/vfx/vfx_free/Effect_Constellation_1_299x313.png",
		"h": 6, "v": 5, "fps": 32.0, "px": 0.0072, "tint": Color(0.76, 0.95, 1.0),
		"light_color": Color(0.56, 0.88, 1.0), "light_energy": 3.6, "light_range": 9.5,
	},
	"magma_eruption": {
		"path": "res://assets/vfx/vfx_free/Effect_Magma_1_381x186.png",
		"h": 6, "v": 5, "fps": 30.0, "px": 0.0074, "tint": Color(1.0, 0.78, 0.42),
		"light_color": Color(1.0, 0.44, 0.10), "light_energy": 3.5, "light_range": 8.5,
	},
	"sanctuary_ring": {
		"path": "res://assets/vfx/vfx_free/Effect_EldenRing_1_421x425.png",
		"h": 6, "v": 5, "fps": 28.0, "px": 0.0062, "tint": Color(1.0, 0.92, 0.52),
		"light_color": Color(1.0, 0.86, 0.36), "light_energy": 3.2, "light_range": 8.0,
	},
	"spell_mend": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_heal_001/spell_heal_001_large_red/spritesheet.png",
		"h": 16, "v": 1, "fps": 22.0, "px": 0.022, "tint": Color(0.56, 1.0, 0.68),
		"light_color": Color(0.42, 0.98, 0.58), "light_energy": 2.8, "light_range": 7.0,
	},
	"haste_aura": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_haste_001/spell_haste_001_large_green/spritesheet.png",
		"h": 29, "v": 1, "fps": 26.0, "px": 0.019, "tint": Color(0.52, 1.0, 0.82, 0.88),
		"light_color": Color(0.36, 0.96, 0.78), "light_energy": 2.0, "light_range": 6.5,
	},
	"void_absorb": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_absorb_001/spell_absorb_001_large_violet/spritesheet.png",
		"h": 31, "v": 1, "fps": 28.0, "px": 0.028, "tint": Color(0.86, 0.58, 1.0),
		"light_color": Color(0.68, 0.32, 1.0), "light_energy": 4.2, "light_range": 10.5,
	},
	"anima_surge": {
		"path": "res://assets/vfx/vfx_free/Effect_Anima_1_437x437.png",
		"h": 6, "v": 5, "fps": 30.0, "px": 0.0064, "tint": Color(0.84, 0.66, 1.0),
		"light_color": Color(0.70, 0.42, 1.0), "light_energy": 3.4, "light_range": 9.0,
	},
	"spell_defense_up": {
		"path": "res://assets/vfx/super_pixel/Fantasy Spells/spell_defense_up_001/spell_defense_up_001_large_blue/spritesheet.png",
		"h": 18, "v": 1, "fps": 22.0, "px": 0.024, "tint": Color(0.82, 0.96, 1.0),
		"light_color": Color(0.55, 0.88, 1.0), "light_energy": 3.2, "light_range": 8.0,
	},
	"aegis_aura": {
		"path": "res://assets/vfx/vfx_free/Effect_Charged_1_321x371.png",
		"h": 7, "v": 6, "fps": 26.0, "px": 0.0056, "tint": Color(0.95, 0.90, 0.56, 0.72),
		"light_color": Color(0.96, 0.86, 0.45), "light_energy": 1.6, "light_range": 5.5,
	},
	"wheel_slash": {
		"path": "res://assets/vfx/vfx_free/Effect_Wheel_1_273x273.png",
		"h": 6, "v": 5, "fps": 38.0, "px": 0.0115, "tint": Color(1.0, 0.76, 0.34),
		"light_color": Color(1.0, 0.65, 0.22), "light_energy": 3.0, "light_range": 7.5,
	},
	"dash_flash": {
		"path": "res://assets/vfx/vfx_free/Effect_Hyperspeed_1_517x515.png",
		"h": 6, "v": 5, "fps": 42.0, "px": 0.0046, "tint": Color(0.72, 0.96, 1.0),
		"light_color": Color(0.55, 0.90, 1.0), "light_energy": 2.6, "light_range": 6.5,
	},
	"breaker_impact": {
		"path": "res://assets/vfx/vfx_free/Effect_Impact_1_291x301.png",
		"h": 6, "v": 5, "fps": 36.0, "px": 0.0110, "tint": Color(1.0, 0.68, 0.22),
		"light_color": Color(1.0, 0.52, 0.14), "light_energy": 3.8, "light_range": 9.0,
	},
	"blood_impact": {
		"path": "res://assets/vfx/vfx_free/Effect_BloodImpact_1_69x60.png",
		"h": 6, "v": 5, "fps": 36.0, "px": 0.0160, "tint": Color(1.0, 0.34, 0.28),
		"light_color": Color(0.95, 0.25, 0.22), "light_energy": 1.6, "light_range": 4.2,
	},
	"dithered_fire": {
		"path": "res://assets/vfx/vfx_free/Effect_DitheredFire_1_517x246.png",
		"h": 6, "v": 5, "fps": 34.0, "px": 0.0054, "tint": Color(1.0, 0.72, 0.28),
		"light_color": Color(1.0, 0.48, 0.14), "light_energy": 3.2, "light_range": 8.0,
	},
	"explosion_2": {
		"path": "res://assets/vfx/vfx_free/Effect_Explosion2_1_355x355.png",
		"h": 6, "v": 5, "fps": 34.0, "px": 0.0068, "tint": Color(1.0, 0.78, 0.44),
		"light_color": Color(1.0, 0.52, 0.18), "light_energy": 3.8, "light_range": 9.5,
	},
	"kaboom": {
		"path": "res://assets/vfx/vfx_free/Effect_Kabooms_1_401x325.png",
		"h": 6, "v": 5, "fps": 36.0, "px": 0.0065, "tint": Color(1.0, 0.86, 0.46),
		"light_color": Color(1.0, 0.66, 0.22), "light_energy": 3.6, "light_range": 9.0,
	},
	"power_chords": {
		"path": "res://assets/vfx/vfx_free/Effect_PowerChords_1_517x353.png",
		"h": 6, "v": 5, "fps": 32.0, "px": 0.0052, "tint": Color(1.0, 0.90, 0.52),
		"light_color": Color(1.0, 0.84, 0.36), "light_energy": 3.0, "light_range": 7.5,
	},
	"worm_poison": {
		"path": "res://assets/vfx/vfx_free/Effect_Worm_1_413x369.png",
		"h": 6, "v": 5, "fps": 32.0, "px": 0.0060, "tint": Color(0.42, 0.96, 0.48),
		"light_color": Color(0.32, 0.92, 0.44), "light_energy": 2.4, "light_range": 6.5,
	},
}

static var _tex_cache: Dictionary = {}

var _sprite: Sprite3D = null
var _light: OmniLight3D = null
var _fps: float = 30.0
var _total_frames: int = 1
var _elapsed: float = 0.0
var _loop_duration: float = 0.0 # > 0 loops for that many seconds (e.g. Electric Shield)
var _base_light_energy: float = 0.0


static func spawn(parent: Node, preset_name: String, world_pos: Vector3, scale_mult: float = 1.0, loop_seconds: float = 0.0) -> BillboardVFX:
	if parent == null or not PRESETS.has(preset_name):
		return null
	var vfx := BillboardVFX.new()
	parent.add_child(vfx)
	vfx.global_position = world_pos
	vfx.setup(preset_name, scale_mult, loop_seconds)
	return vfx


func setup(preset_name: String, scale_mult: float = 1.0, loop_seconds: float = 0.0, spawn_light: bool = true) -> void:
	var cfg: Dictionary = PRESETS[preset_name] as Dictionary
	var tex_path: String = str(cfg.get("path", ""))
	var tex: Texture2D = _load_cached(tex_path)
	if tex == null:
		queue_free()
		return

	var h: int = int(cfg.get("h", 1))
	var v: int = int(cfg.get("v", 1))
	_fps = float(cfg.get("fps", 30.0))
	_total_frames = maxi(1, h * v)
	_loop_duration = loop_seconds

	_sprite = Sprite3D.new()
	_sprite.texture = tex
	_sprite.hframes = h
	_sprite.vframes = v
	_sprite.frame = 0
	_sprite.pixel_size = float(cfg.get("px", 0.01)) * scale_mult
	_sprite.modulate = cfg.get("tint", Color.WHITE) as Color
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.transparent = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.render_priority = 4
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if tex_path.contains("super_pixel") else BaseMaterial3D.TEXTURE_FILTER_LINEAR
	add_child(_sprite)

	_base_light_energy = float(cfg.get("light_energy", 0.0))
	if spawn_light and _base_light_energy > 0.05:
		_light = OmniLight3D.new()
		_light.light_color = cfg.get("light_color", Color.WHITE) as Color
		_light.light_energy = _base_light_energy
		_light.omni_range = float(cfg.get("light_range", 6.0)) * clampf(scale_mult, 0.7, 2.0)
		_light.shadow_enabled = false
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 38.0
		_light.distance_fade_length = 12.0
		add_child(_light)


func _process(delta: float) -> void:
	if _sprite == null:
		queue_free()
		return
	_elapsed += delta
	var frame_idx: int = int(floor(_elapsed * _fps))
	if _loop_duration > 0.0:
		if _elapsed >= _loop_duration:
			queue_free()
			return
		_sprite.frame = frame_idx % _total_frames
		if _light != null:
			var fade: float = clampf((_loop_duration - _elapsed) / 0.35, 0.0, 1.0)
			_light.light_energy = _base_light_energy * fade
	else:
		if frame_idx >= _total_frames:
			queue_free()
			return
		_sprite.frame = frame_idx
		if _light != null:
			var t_prog: float = float(frame_idx) / float(_total_frames)
			_light.light_energy = _base_light_energy * maxf(0.0, 1.0 - t_prog * 1.15)


static func _load_cached(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t
