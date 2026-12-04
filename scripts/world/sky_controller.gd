class_name SkyController
extends RefCounted
## Configures the stylized sky shader (assets/shaders/sky/shader/main.gdshader)
## with vivid Ghibli/BotW day/sunset/night colors, drifting layered clouds,
## procedural starfield noise, real sun/moon discs, and fog_sky_affect=0.04 so
## distance fog NEVER washes out the sky!

const SKY_SHADER_PATH := "res://assets/shaders/sky/shader/main.gdshader"
const CLOUD_01_PATH := "res://assets/shaders/sky/textures/clouds/clouds_01.tres"
const CLOUD_02_PATH := "res://assets/shaders/sky/textures/clouds/clouds_02.tres"
const CLOUD_05_PATH := "res://assets/shaders/sky/textures/clouds/clouds_05.tres"


static func apply_to_environment(world_env: WorldEnvironment, cloud_density: float = 1.35) -> ShaderMaterial:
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

	# Layered drifting clouds
	if ResourceLoader.exists(CLOUD_01_PATH):
		mat.set_shader_parameter("cloud_tex_01", load(CLOUD_01_PATH))
	if ResourceLoader.exists(CLOUD_02_PATH):
		mat.set_shader_parameter("cloud_tex_02", load(CLOUD_02_PATH))
	mat.set_shader_parameter("cloud_color", Color(1.0, 0.99, 0.96, 1.0))
	mat.set_shader_parameter("cloud_tiling", Vector2(1.25, 1.25))
	mat.set_shader_parameter("wind_speed", Vector2(0.18, 0.09))
	mat.set_shader_parameter("cloud_density", cloud_density)
	mat.set_shader_parameter("cloud_depth", 2.2)
	mat.set_shader_parameter("cloud_shape_exponent", 1.55)
	mat.set_shader_parameter("cloud_occlude_exponent", 1.2)

	# Starfield noise textures for starry nights
	mat.set_shader_parameter("night_noise_01", _make_star_noise(101, 0.12))
	mat.set_shader_parameter("night_noise_02", _make_star_noise(202, 0.04))

	# Sun & Moon discs
	mat.set_shader_parameter("sun_scale", 0.042)
	mat.set_shader_parameter("sun_strength", 14.0)
	mat.set_shader_parameter("sun_color", Color(1.0, 0.93, 0.65, 1.0))
	mat.set_shader_parameter("moon_scale", 0.028)
	mat.set_shader_parameter("moon_strength", 10.0)
	mat.set_shader_parameter("moon_color", Color(0.70, 0.80, 1.0, 1.0))

	var sky := Sky.new()
	sky.sky_material = mat

	var env: Environment = world_env.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65

	# Cinematic ACES Tonemapping + Color Grading + Crisp Stylized Screen Bloom + Aerial Depth/Valley Fog
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.14

	# Lush stylized Bloom halo on sun horizon, torches, lanterns, fireflies, weapon glints & magic gems
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.72
	env.glow_strength = 0.96
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.90
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.45)
	env.set("glow_levels/3", 1.0)
	env.set("glow_levels/4", 0.80)
	env.set("glow_levels/5", 0.45)
	env.set("glow_levels/6", 0.18)
	env.set("glow_levels/7", 0.0)

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.35

	# Stylized Depth + Low-Valley Mist Fog: crystal-clear hero foreground, sun-scattered haze on distant ridges!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 32.0
	env.fog_depth_end = 280.0
	env.fog_depth_curve = 1.35
	env.fog_sun_scatter = 0.55
	env.fog_height = -1.5
	env.fog_height_density = 0.035
	env.fog_sky_affect = 0.12
	return mat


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

	# In Godot DirectionalLight3D, LIGHT0_DIRECTION in sky shader = +sun.basis.z
	var sun_elev: float = sun.global_transform.basis.z.y
	var day_amt: float = clampf((sun_elev + 0.08) * 1.4, 0.0, 1.0)
	var sunset_amt: float = clampf(1.0 - absf(sun_elev) * 3.4, 0.0, 1.0)
	var is_night: bool = sun_elev < -0.08

	sun.light_energy = lerpf(0.22, 1.65, day_amt)
	var day_sun := Color(1.0, 0.96, 0.84)
	var sunset_sun := Color(1.0, 0.54, 0.22)
	var night_moon := Color(0.42, 0.56, 0.88)
	sun.light_color = night_moon.lerp(day_sun, day_amt).lerp(sunset_sun, sunset_amt * 0.78)

	var env: Environment = world_env.environment
	if env != null:
		env.ambient_light_energy = lerpf(0.28, 0.72, day_amt)
		var base_fog_col: Color = Color(0.08, 0.14, 0.28).lerp(Color(0.66, 0.84, 0.97), day_amt).lerp(Color(0.96, 0.56, 0.30), sunset_amt * 0.78)
		var lit_biome_fog: Color = biome_fog_color * lerpf(0.32, 1.0, day_amt)
		env.fog_light_color = base_fog_col.lerp(lit_biome_fog, clampf(biome_fog_weight, 0.0, 0.85))
		env.fog_light_energy = lerpf(0.58, 1.18, day_amt)
		env.fog_depth_begin = lerpf(18.0, 34.0, day_amt) * biome_fog_range_mult
		env.fog_depth_end = lerpf(165.0, 290.0, day_amt) * biome_fog_range_mult
		env.fog_sun_scatter = lerpf(0.18, 0.58, clampf(day_amt + sunset_amt * 0.65, 0.0, 1.0))
		# Slightly dreamier bloom at sunset & starry night so torches, fireflies, and horizon glow richly!
		env.glow_bloom = lerpf(0.22, 0.32, clampf(sunset_amt * 0.8 + (1.0 - day_amt) * 0.45, 0.0, 1.0))

	if sky_mat != null:
		sky_mat.set_shader_parameter("day_night_mix", clampf(sun_elev, -1.0, 1.0))
		var cloud_col: Color = Color(0.28, 0.34, 0.48).lerp(Color(1.0, 0.99, 0.96), day_amt).lerp(Color(1.0, 0.72, 0.52), sunset_amt * 0.75)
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
