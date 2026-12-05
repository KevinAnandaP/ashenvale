class_name SkyController
extends RefCounted
## Configures the stylized sky shader (assets/shaders/sky/shader/main.gdshader)
## with vivid Ghibli/BotW day/sunset/night colors, drifting layered clouds,
## procedural starfield noise, real sun/moon discs, and fog_sky_affect=0.04 so
## distance fog NEVER washes out the sky!

const SKY_SHADER_PATH := "res://assets/shaders/sky/shader/main.gdshader"
const CLOUD_01_PATH := "res://assets/shaders/sky/textures/clouds/clouds_01.tres"
const CLOUD_02_PATH := "res://assets/shaders/sky/textures/clouds/clouds_02.tres"
const CLOUD_03_PATH := "res://assets/shaders/sky/textures/clouds/clouds_03.tres"
const CLOUD_04_PATH := "res://assets/shaders/sky/textures/clouds/clouds_04.tres"
const CLOUD_05_PATH := "res://assets/shaders/sky/textures/clouds/clouds_05.tres"
const CLOUD_06_PATH := "res://assets/shaders/sky/textures/clouds/clouds_06.tres"
const CLOUD_07_PATH := "res://assets/shaders/sky/textures/clouds/clouds_07.tres"


static func apply_to_environment(world_env: WorldEnvironment, cloud_density: float = 0.60, cloud_preset: int = 0) -> ShaderMaterial:
	if world_env == null or world_env.environment == null:
		return null
	if not ResourceLoader.exists(SKY_SHADER_PATH):
		push_warning("SkyController: Missing sky shader at " + SKY_SHADER_PATH)
		return null

	var sh: Shader = load(SKY_SHADER_PATH) as Shader
	if sh == null:
		return null

	var mat := ShaderMaterial.new()
	mat.shader = sh

	# Sky & Horizon Palettes (vivid blue day, fiery golden sunset, deep starry night)
	mat.set_shader_parameter("sky_day", Color(0.10, 0.48, 0.92, 1.0))
	mat.set_shader_parameter("horizon_day", Color(0.68, 0.89, 0.98, 1.0))
	mat.set_shader_parameter("sky_sunset", Color(0.22, 0.20, 0.46, 1.0))
	mat.set_shader_parameter("horizon_sunset", Color(0.98, 0.45, 0.14, 1.0))
	mat.set_shader_parameter("sky_night", Color(0.03, 0.06, 0.14, 1.0))
	mat.set_shader_parameter("horizon_night", Color(0.08, 0.14, 0.26, 1.0))
	mat.set_shader_parameter("use_directional_light", true)
	mat.set_shader_parameter("horizon_exponent", 2.2)

	# Layered drifting fluffy clouds using all 7 curated cloud noise presets across scenes!
	var c1: String = CLOUD_01_PATH
	var c2: String = CLOUD_02_PATH
	if cloud_preset == 1:
		c1 = CLOUD_03_PATH
		c2 = CLOUD_04_PATH
	elif cloud_preset == 2:
		c1 = CLOUD_06_PATH
		c2 = CLOUD_07_PATH
	elif cloud_preset == 3:
		c1 = CLOUD_05_PATH
		c2 = CLOUD_02_PATH
	if ResourceLoader.exists(c1):
		mat.set_shader_parameter("cloud_tex_01", load(c1))
	if ResourceLoader.exists(c2):
		mat.set_shader_parameter("cloud_tex_02", load(c2))
	mat.set_shader_parameter("cloud_color", Color(0.96, 0.97, 0.99, 1.0))
	mat.set_shader_parameter("cloud_tiling", Vector2(1.15, 1.15))
	mat.set_shader_parameter("wind_speed", Vector2(0.16, 0.08))
	mat.set_shader_parameter("cloud_density", clampf(cloud_density, 0.25, 0.72))
	mat.set_shader_parameter("cloud_depth", 1.8)
	mat.set_shader_parameter("cloud_shape_exponent", 2.0)
	mat.set_shader_parameter("cloud_occlude_exponent", 2.6)

	# Starfield noise textures for starry nights
	mat.set_shader_parameter("night_noise_01", _make_star_noise(101, 0.12))
	mat.set_shader_parameter("night_noise_02", _make_star_noise(202, 0.04))

	# Crisp visible Sun & Moon discs (bright enough to catch subtle HDR bloom without blowing out sky!)
	mat.set_shader_parameter("sun_scale", 0.068)
	mat.set_shader_parameter("sun_strength", 4.5)
	mat.set_shader_parameter("sun_color", Color(1.0, 0.94, 0.72, 1.0))
	mat.set_shader_parameter("moon_scale", 0.048)
	mat.set_shader_parameter("moon_strength", 4.0)
	mat.set_shader_parameter("moon_color", Color(0.76, 0.86, 1.0, 1.0))

	var sky := Sky.new()
	sky.sky_material = mat
	# Incremental sky radiance updates ensure ambient IBL shifts smoothly from sunlit day to dark night!
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	var env: Environment = world_env.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.48
	env.ambient_light_color = Color(0.58, 0.76, 0.94)

	# Balanced ACES Tonemapping + Subtle HDR Bloom (ONLY true light sources bloom, never grass/armor/sky!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.10

	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.34
	env.glow_strength = 0.72
	env.glow_bloom = 0.07
	env.glow_hdr_threshold = 1.38
	env.glow_hdr_scale = 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.22)
	env.set("glow_levels/3", 0.60)
	env.set("glow_levels/4", 0.35)
	env.set("glow_levels/5", 0.12)
	env.set("glow_levels/6", 0.0)
	env.set("glow_levels/7", 0.0)

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.25

	# Light Stylized Distance Fog: completely crisp near & mid-range, subtle painterly haze on distant ridges!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 560.0
	env.fog_depth_curve = 1.65
	env.fog_light_energy = 0.72
	env.fog_sun_scatter = 0.26
	env.fog_height = -3.0
	env.fog_height_density = 0.010
	env.fog_sky_affect = 0.02

	# Apply player's persisted Bloom & Fog sliders immediately!
	apply_graphics_settings(world_env, 1.0, 0.0, 1.0)
	return mat


## Applies the player's Bloom & Fog slider settings (0.0 = Off .. 1.0 = Full) live to any WorldEnvironment.
static func apply_graphics_settings(
	world_env: WorldEnvironment,
	day_amt: float = 1.0,
	sunset_amt: float = 0.0,
	biome_fog_range_mult: float = 1.0
) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	var bloom_s: float = 0.35
	var fog_s: float = 0.35
	var render_dist: float = 200.0
	var sm: Node = world_env.get_node_or_null("/root/SaveManager")
	if sm != null:
		var sdict: Dictionary = sm.get("settings") as Dictionary
		if sdict != null:
			bloom_s = clampf(float(sdict.get("bloom_strength", 0.35)), 0.0, 1.0)
			fog_s = clampf(float(sdict.get("fog_strength", 0.35)), 0.0, 1.0)
			render_dist = clampf(float(sdict.get("render_distance", 200)), 120.0, 360.0)

	# Auto-toggle lightweight half-res SSAO off at lowest 120m Fast render distance for max FPS!
	env.ssao_enabled = render_dist > 130.0

	# 1. Live Bloom slider (0% = Off, 35% = Subtle Default, 100% = Lush Cinematic Halo)
	if bloom_s <= 0.005:
		env.glow_enabled = false
	else:
		env.glow_enabled = true
		env.glow_intensity = lerpf(0.10, 0.78, bloom_s)
		env.glow_strength = lerpf(0.48, 1.05, bloom_s)
		env.glow_hdr_threshold = lerpf(1.62, 0.96, bloom_s)
		var base_bloom: float = lerpf(0.02, 0.28, bloom_s)
		var evening_boost: float = lerpf(1.0, 1.45, clampf(sunset_amt * 0.7 + (1.0 - day_amt) * 0.45, 0.0, 1.0))
		env.glow_bloom = base_bloom * evening_boost

	# 2. Live Fog slider (0% = Off, 35% = Crisp Distant Mist, 100% = Dense Atmospheric Haze)
	if fog_s <= 0.005:
		env.fog_enabled = false
	else:
		env.fog_enabled = true
		var day_begin: float = lerpf(165.0, 26.0, fog_s)
		var night_begin: float = lerpf(90.0, 14.0, fog_s)
		var day_end: float = lerpf(920.0, 220.0, fog_s)
		var night_end: float = lerpf(560.0, 145.0, fog_s)
		env.fog_depth_begin = lerpf(night_begin, day_begin, day_amt) * biome_fog_range_mult
		env.fog_depth_end = lerpf(night_end, day_end, day_amt) * biome_fog_range_mult
		env.fog_depth_curve = lerpf(2.0, 1.25, fog_s)
		env.fog_light_energy = lerpf(0.36, 0.62, day_amt) * lerpf(0.75, 1.38, fog_s)
		env.fog_sun_scatter = lerpf(0.08, 0.20, clampf(day_amt + sunset_amt * 0.5, 0.0, 1.0)) * lerpf(0.6, 2.2, fog_s)
		env.fog_height_density = lerpf(0.003, 0.032, fog_s)


## Updates DirectionalLight3D orbit + Environment lighting/fog/bloom for time_0_to_1
## (0.0=Midnight, 0.25=Sunrise, 0.50=Noon, 0.75=Sunset) with optional biome fog styling.
static func update_day_night(
	time_0_to_1: float,
	sun: DirectionalLight3D,
	world_env: WorldEnvironment,
	sky_mat: ShaderMaterial,
	biome_fog_color: Color = Color(0.66, 0.84, 0.97),
	biome_fog_weight: float = 0.0,
	biome_fog_range_mult: float = 1.0
) -> Dictionary:
	# Orbit sun cleanly around X so LIGHT0_DIRECTION.y goes -1 (midnight) -> 0 (sunrise) -> +1 (noon) -> 0 (sunset)
	var orbit_deg: float = 90.0 - time_0_to_1 * 360.0
	sun.rotation_degrees = Vector3(orbit_deg, -38.0, 0.0)
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY

	# In Godot DirectionalLight3D, LIGHT0_DIRECTION in sky shader = +sun.basis.z
	var sun_elev: float = sun.global_transform.basis.z.y
	# Strictly zero sunlight when the sun dips below the horizon so it NEVER shines upward through terrain/trees!
	var sun_above: float = clampf(sun_elev * 3.8, 0.0, 1.0)
	var day_amt: float = clampf((sun_elev + 0.05) * 1.45, 0.0, 1.0)
	var moon_amt: float = clampf((-sun_elev - 0.04) * 2.4, 0.0, 1.0)
	var sunset_amt: float = clampf(1.0 - absf(sun_elev) * 3.4, 0.0, 1.0)
	var is_night: bool = sun_elev < -0.06

	sun.light_energy = lerpf(0.0, 1.38, pow(sun_above, 0.75))
	sun.shadow_enabled = sun_above > 0.02
	var day_sun := Color(1.0, 0.96, 0.86)
	var sunset_sun := Color(1.0, 0.54, 0.22)
	sun.light_color = sunset_sun.lerp(day_sun, clampf(sun_elev * 2.4, 0.0, 1.0))

	# Dedicated downward Moon DirectionalLight3D (LIGHT_ONLY so it never disrupts sky shader's LIGHT0!)
	var moon: DirectionalLight3D = _get_or_create_moon_light(sun)
	if moon != null:
		moon.basis = sun.basis * Basis(Vector3.RIGHT, PI)
		moon.light_color = Color(0.32, 0.48, 0.86)
		moon.light_energy = lerpf(0.0, 0.24, moon_amt)
		moon.shadow_enabled = moon_amt > 0.05

	var env: Environment = world_env.environment
	if env != null:
		# Dynamically grade ambient light color & energy all the way down to deep midnight blue!
		var night_amb := Color(0.04, 0.07, 0.15)
		var sunset_amb := Color(0.56, 0.38, 0.28)
		var day_amb := Color(0.58, 0.76, 0.94)
		env.ambient_light_color = night_amb.lerp(day_amb, day_amt).lerp(sunset_amb, sunset_amt * 0.65)
		env.ambient_light_energy = lerpf(0.14, 0.58, day_amt)

		var base_fog_col: Color = Color(0.04, 0.07, 0.16).lerp(Color(0.62, 0.80, 0.94), day_amt).lerp(Color(0.92, 0.56, 0.32), sunset_amt * 0.72)
		var lit_biome_fog: Color = biome_fog_color * lerpf(0.14, 0.94, day_amt)
		env.fog_light_color = base_fog_col.lerp(lit_biome_fog, clampf(biome_fog_weight, 0.0, 0.65))
		apply_graphics_settings(world_env, day_amt, sunset_amt, biome_fog_range_mult)

	if sky_mat != null:
		sky_mat.set_shader_parameter("day_night_mix", clampf(sun_elev, -1.0, 1.0))
		var cloud_col: Color = Color(0.07, 0.10, 0.19).lerp(Color(0.96, 0.97, 0.99), day_amt).lerp(Color(0.98, 0.68, 0.46), sunset_amt * 0.75)
		sky_mat.set_shader_parameter("cloud_color", cloud_col)

	var label: String = "Midday"
	if time_0_to_1 < 0.20 or time_0_to_1 >= 0.82:
		label = "Starry Night"
	elif time_0_to_1 < 0.33:
		label = "Sunrise"
	elif time_0_to_1 < 0.65:
		label = "Sunlit Day"
	elif time_0_to_1 < 0.76:
		label = "Golden Hour"
	else:
		label = "Sunset"

	return {"label": label, "is_night": is_night, "day_amt": day_amt}


static func _get_or_create_moon_light(sun: DirectionalLight3D) -> DirectionalLight3D:
	if sun == null or sun.get_parent() == null:
		return null
	var parent: Node = sun.get_parent()
	var existing: DirectionalLight3D = parent.get_node_or_null("MoonLight") as DirectionalLight3D
	if existing != null:
		return existing
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.light_color = Color(0.32, 0.48, 0.86)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	moon.directional_shadow_max_distance = 120.0
	parent.add_child(moon)
	return moon


static func _make_star_noise(seed_val: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = freq
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = n
	return nt
