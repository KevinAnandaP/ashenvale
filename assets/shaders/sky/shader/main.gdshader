shader_type sky;

group_uniforms Sky;
uniform vec4 sky_day : source_color = vec4(0.0,0.3,0.7,1.0);
uniform vec4 horizon_day : source_color = vec4(0.75,0.85,0.85,1.0);
uniform vec4 horizon_sunset : source_color = vec4(0.9,0.4,0.1,1.0);
uniform vec4 sky_sunset : source_color = vec4(0.15, 0.2, 0.4, 1.0);
uniform vec4 horizon_night : source_color = vec4(0.1, 0.15, 0.2, 1.0);
uniform vec4 sky_night : source_color = vec4(0.05, 0.10, 0.15, 1.0);
uniform float day_night_mix : hint_range(-1.0, 1.0, 0.1) = 0.8;
uniform bool use_directional_light = true;
uniform float horizon_exponent = 2.0;
uniform float sunset_amount_exponent = 0.7;
uniform float night_amount_exponent = 4.0;

group_uniforms Clouds;
uniform sampler2D cloud_tex_01;
uniform sampler2D cloud_tex_02;
uniform vec4 cloud_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec2 cloud_tiling = vec2(1.0);
uniform vec2 wind_speed = vec2(0.5);
uniform float cloud_density : hint_range(0.0, 5.0, 0.1) = 0.7;
uniform float cloud_depth = 2.0;
uniform float cloud_shape_exponent = 2.0;
uniform float cloud_occlude_exponent = 1.0;

group_uniforms Stars;
uniform sampler2D night_noise_01;
uniform sampler2D night_noise_02;

group_uniforms Sun;
uniform float sun_scale = 0.05;
uniform float sun_strength = 15.0;
uniform vec4 sun_color : source_color = vec4(1.0,0.9,0.0,1.0);

group_uniforms Moon;
uniform float moon_scale = 0.03;
uniform float moon_strength = 15.0;
uniform vec4 moon_color : source_color = vec4(0.5,0.55,0.7,1.0);

float plane_intersection(vec3 origin, vec3 normal, vec3 ray_start, vec3 ray_dir) {
	return dot(origin - ray_start, normal) / dot(ray_dir, normal);
}

float get_cloud_height(sampler2D tex, vec2 uv) {
	float height = texture(tex, uv).r;
	height = clamp((height - (1.0 - cloud_density)) / max(cloud_density, 0.001), 0.0, 1.0);
	return pow(height, cloud_shape_exponent);
}

void sky() {
	float t = plane_intersection(vec3(0.0, 1.0, 0.0), vec3(0.0, -1.0, 0.0), vec3(0.0), EYEDIR);

	float blend = day_night_mix;
	if (use_directional_light) {
		blend = LIGHT0_DIRECTION.y;
	}

	vec3 sky = vec3(0.0);
	vec3 horizon_color = vec3(0.0);
	vec3 sky_color = vec3(0.0);

	float cloud_value = 0.0;
	float cloud_lit = 1.0;
	if (t >= 0.0) {
		vec3 wind = vec3(wind_speed.x, 0.0, wind_speed.y) * TIME * 0.1;
		vec3 tiling = vec3(cloud_tiling.x, 1.0, cloud_tiling.y) * 0.2;
		vec3 cloud_pos1 = EYEDIR * t * tiling + wind;
		vec3 cloud_pos2 = EYEDIR * t * tiling + (wind * 0.5);

		float height1 = get_cloud_height(cloud_tex_01, cloud_pos1.xz);
		float height2 = get_cloud_height(cloud_tex_02, cloud_pos2.xz);
		cloud_pos1 += EYEDIR * height1 * cloud_depth * 0.1;
		cloud_pos2 += EYEDIR * height2 * cloud_depth * 0.1;
		height1 = get_cloud_height(cloud_tex_01, cloud_pos1.xz);
		height2 = get_cloud_height(cloud_tex_02, cloud_pos2.xz);
		cloud_value = min(height1, height1 * height2);

		// Directional cloud self-shadowing toward the sun/moon for volumetric Ghibli puff depth!
		vec2 light_step = normalize(LIGHT0_DIRECTION.xz + vec2(0.0001)) * 0.045;
		float h_toward_sun = get_cloud_height(cloud_tex_01, cloud_pos1.xz + light_step);
		cloud_lit = clamp(1.0 - (h_toward_sun - height1) * 1.65, 0.42, 1.18);

		cloud_value *= smoothstep(0.0, 0.2, EYEDIR.y);
	}

	float sun_dot = clamp(dot(EYEDIR, LIGHT0_DIRECTION), 0.0, 1.0);
	float sun_distance = clamp(1.0 - distance(EYEDIR, LIGHT0_DIRECTION) - pow(cloud_value, cloud_occlude_exponent), 0.0, 1.0);
	float sun_disc = clamp(smoothstep(1.0 - sun_scale, 1.0, sun_distance), 0.0, 1.0);
	float sun_corona = pow(sun_dot, 18.0) * 0.32 * (1.0 - cloud_value * 0.7);
	float sun_glow = clamp(pow(sun_distance, 4.0) * 0.08 + sun_corona * 0.12, 0.0, 1.0);
	vec3 sun = mix(vec3(0.0), sun_color.rgb * sun_strength, max(sun_disc, sun_glow));

	float moon_dot = clamp(dot(EYEDIR, -LIGHT0_DIRECTION), 0.0, 1.0);
	float moon_distance = clamp(1.0 - distance(EYEDIR, -LIGHT0_DIRECTION) - pow(cloud_value, cloud_occlude_exponent * 2.0), 0.0, 1.0);
	float moon_disc = clamp(smoothstep(1.0 - moon_scale, 1.0, moon_distance), 0.0, 1.0);
	float moon_halo = pow(moon_dot, 24.0) * 0.22 * (1.0 - cloud_value * 0.7);
	float moon_glow = clamp(pow(moon_distance, 8.0) * 0.07 + moon_halo * 0.14, 0.0, 1.0);
	vec3 moon = mix(vec3(0.0), moon_color.rgb * moon_strength, max(moon_disc, moon_glow));

	// Twinkling procedural night starfield
	vec2 star_uv = (EYEDIR / ((1.0 - abs(t) * 0.05))).xz;
	float night_noise = texture(night_noise_02, star_uv).r;
	float star_raw = texture(night_noise_01, star_uv).r;
	float star_twinkle = 0.72 + 0.28 * sin(TIME * 2.4 + star_raw * 62.83 + night_noise * 18.0);
	float stars = smoothstep(0.89, 0.95, star_raw) * star_twinkle;
	float night_blend = clamp(0.0 - blend, 0.0, 1.0);
	stars = clamp(clamp((stars - cloud_value * 2.2), 0.0, 1.0) * night_blend, 0.0, 1.0) + (night_noise * 0.008 * night_blend);

	horizon_color = mix(horizon_sunset, horizon_day, clamp(blend, 0.0, 1.0)).rgb;
	horizon_color = mix(horizon_night.rgb, horizon_color, pow(clamp(1.0 + blend, 0.0, 1.0), 4.0)).rgb;

	vec3 sky_night_mix = sky_night.rgb * (night_noise * 0.5 + 0.5);
	sky_color = mix(sky_sunset, sky_day, clamp(blend, 0.0, 1.0)).rgb;
	sky_color = mix(sky_night_mix, sky_color, clamp(pow(1.0 + blend, 4.0), 0.0, 1.0)).rgb;

	sky = mix(sky_color, horizon_color, pow(1.0 - abs(EYEDIR.y), horizon_exponent));

	// Subtle Mie atmospheric forward-scatter warmth toward the sun near sunrise/sunset (zero at night!)
	float sunset_band = clamp(1.0 - abs(blend) * 2.6, 0.0, 1.0);
	float sun_scatter_vis = clamp(blend + 0.22, 0.0, 1.0);
	sky += sun_color.rgb * pow(sun_dot, 5.0) * (0.10 + sunset_band * 0.26) * sun_scatter_vis * clamp(EYEDIR.y + 0.35, 0.0, 1.0);

	// Painterly shaded clouds with warm silver-lining near the sun!
	vec3 cloud_shadow_tint = mix(sky_color * 0.75, horizon_color * 0.85, 0.55);
	vec3 shaded_cloud = mix(cloud_shadow_tint, cloud_color.rgb, clamp(cloud_lit, 0.0, 1.0));
	float silver_lining = pow(sun_dot, 8.0) * smoothstep(0.05, 0.45, cloud_value) * (1.0 - smoothstep(0.45, 0.92, cloud_value)) * clamp(blend + 0.35, 0.0, 1.0);
	shaded_cloud += sun_color.rgb * silver_lining * 0.42;
	sky = mix(sky, shaded_cloud, pow(cloud_value, 0.8));

	sky += stars * 1.15;

	sky = mix(sky, mix(sky_color * 0.5, horizon_color, EYEDIR.y + 1.0).rgb, clamp(pow(1.0 - EYEDIR.y, 2.0), 0.0, 1.0));
	if (use_directional_light) {
		sky += sun * clamp(pow(EYEDIR.y + 1.0, 16.0), 0.0, 1.0);
		sky += moon * clamp(pow(EYEDIR.y + 1.0, 16.0), 0.0, 1.0);
	}

	COLOR = sky;
}
