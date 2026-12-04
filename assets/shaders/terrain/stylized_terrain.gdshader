shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Upgraded HD Stylized Multi-Biome Terrain Shader (Ghibli / BotW stylized look).
// Features:
// - 4 distinct biome palettes (Emerald Meadow, Amber Autumn, Sunbleached Desert, Shadowed Twisted Grove)
// - Rolling cloud-dapple shadows drifting across the landscape
// - Stratified cliff faces with mossy upper ledges & alpine slate mountain rim peaks
// - Wind-rippled desert sand with subtle sunlit quartz sparkle
// - Procedural HD surface micro-normals + crevice AO depth

uniform vec3 grass_color_a : source_color = vec3(0.32, 0.61, 0.14);
uniform vec3 grass_color_b : source_color = vec3(0.55, 0.79, 0.21);
uniform vec3 grass_dark : source_color = vec3(0.20, 0.42, 0.11);

uniform vec3 autumn_color_a : source_color = vec3(0.75, 0.48, 0.13);
uniform vec3 autumn_color_b : source_color = vec3(0.93, 0.71, 0.21);
uniform vec3 autumn_dark : source_color = vec3(0.50, 0.27, 0.08);

uniform vec3 grove_color_a : source_color = vec3(0.16, 0.30, 0.24);
uniform vec3 grove_color_b : source_color = vec3(0.25, 0.42, 0.33);
uniform vec3 grove_dark : source_color = vec3(0.11, 0.18, 0.20);

uniform vec3 dirt_color_a : source_color = vec3(0.58, 0.44, 0.25);
uniform vec3 dirt_color_b : source_color = vec3(0.76, 0.61, 0.37);

uniform vec3 sand_color_a : source_color = vec3(0.81, 0.65, 0.34);
uniform vec3 sand_color_b : source_color = vec3(0.95, 0.82, 0.51);

uniform vec3 cliff_color_a : source_color = vec3(0.38, 0.41, 0.38);
uniform vec3 cliff_color_b : source_color = vec3(0.55, 0.58, 0.51);
uniform vec3 desert_cliff_a : source_color = vec3(0.66, 0.42, 0.19);
uniform vec3 desert_cliff_b : source_color = vec3(0.85, 0.61, 0.33);
uniform vec3 alpine_peak_col : source_color = vec3(0.68, 0.72, 0.78);

// Horizon cutout prevents the low-res distant horizon skirt from ever poking through active valleys!
uniform bool is_horizon_backdrop = false;
uniform vec4 active_bounds = vec4(-80.0, -80.0, 80.0, 80.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_weights;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

float micro_height(vec2 xz, float y_coord, float dirt_w, float sand_w, float rock_w) {
	float grass_grain = value_noise(xz * vec2(3.8, 7.5)) * 0.55 + value_noise(xz * 15.0) * 0.45;
	float dirt_grain = value_noise(xz * 6.5) * 0.5 + value_noise(xz * 19.0) * 0.5;
	float ripple_warp = fbm(xz * 0.16) * 5.0;
	float sand_ripple = sin(xz.x * 1.65 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	float strata = sin(y_coord * 2.5 + fbm(xz * 0.25) * 4.8) * 0.5 + 0.5;
	float rock_crag = fbm(xz * 0.95 + vec2(y_coord * 0.52)) * 0.58 + strata * 0.42;

	float h = mix(grass_grain, sand_ripple, sand_w);
	h = mix(h, dirt_grain, dirt_w);
	h = mix(h, rock_crag, rock_w);
	return h;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_weights = COLOR;
}

void fragment() {
	if (is_horizon_backdrop) {
		if (v_world_pos.x > active_bounds.x && v_world_pos.x < active_bounds.z &&
			v_world_pos.z > active_bounds.y && v_world_pos.z < active_bounds.w) {
			discard;
		}
	}

	vec2 xz = v_world_pos.xz;
	float macro_n = fbm(xz * 0.062);
	float mid_n = fbm(xz * 0.34);
	float fine_n = value_noise(xz * 4.5) * 0.58 + value_noise(xz * 14.0) * 0.42;
	float patch_n = smoothstep(0.22, 0.78, macro_n * 0.66 + mid_n * 0.34);

	// 1. Emerald Meadow Grass
	vec3 col_grass = mix(grass_color_a, grass_color_b, patch_n);
	col_grass = mix(grass_dark, col_grass, smoothstep(0.16, 0.84, fine_n * 0.5 + mid_n * 0.5));

	// 2. Shadowed Twisted Grove Mossy Soil (smoothly enters north of z = -115)
	float grove_z = smoothstep(-95.0, -155.0, v_world_pos.z);
	float grove_x = 1.0 - smoothstep(145.0, 225.0, abs(v_world_pos.x));
	float grove_w = clamp(grove_z * grove_x, 0.0, 1.0);
	vec3 col_grove = mix(grove_color_a, grove_color_b, patch_n);
	col_grove = mix(grove_dark, col_grove, smoothstep(0.20, 0.85, fine_n * 0.5 + mid_n * 0.5));
	col_grass = mix(col_grass, col_grove, grove_w);

	// 3. Amber Autumn Grass
	vec3 col_autumn = mix(autumn_color_a, autumn_color_b, patch_n);
	col_autumn = mix(autumn_dark, col_autumn, smoothstep(0.18, 0.85, fine_n * 0.5 + mid_n * 0.5));

	// 4. Sculpted Dirt Trail with pebbled edges & subtle wheel-rut contrast
	float dirt_pebble = smoothstep(0.28, 0.78, value_noise(xz * 7.8) * 0.55 + mid_n * 0.45);
	vec3 col_dirt = mix(dirt_color_a, dirt_color_b, dirt_pebble);

	// 5. Wind-Rippled Desert Sand + faint sunlit quartz sparkle
	float ripple_warp = fbm(xz * 0.16) * 5.0;
	float sand_ripple = sin(xz.x * 1.65 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	vec3 col_sand = mix(sand_color_a, sand_color_b, clamp(sand_ripple * 0.56 + macro_n * 0.44, 0.0, 1.0));
	float sand_sparkle = smoothstep(0.955, 0.995, value_noise(xz * 26.0 + vec2(0.3, 0.7)));

	float autumn_w = clamp(v_weights.g, 0.0, 1.0);
	float sand_w = clamp(v_weights.b, 0.0, 1.0);

	vec3 ground = mix(col_grass, col_autumn, autumn_w);
	ground = mix(ground, col_sand, sand_w);

	float path_edge = smoothstep(0.18, 0.76, v_weights.r + (mid_n - 0.5) * 0.28);
	float dirt_w = path_edge * (1.0 - sand_w * 0.55);
	ground = mix(ground, col_dirt, dirt_w);

	// 6. Stratified Cliff Rock + Mossy Upper Ledges + High Alpine Rim Peaks
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.15, 0.34, slope + (macro_n - 0.5) * 0.09);
	float strata = sin(v_world_pos.y * 2.5 + macro_n * 5.0) * 0.5 + 0.5;
	float crevice = smoothstep(0.12, 0.82, strata * 0.62 + fine_n * 0.38);
	vec3 moss_rock = mix(cliff_color_a, cliff_color_b, crevice);
	// Soft emerald/amber moss clinging to upward-angled cliff crevices
	float cliff_moss = smoothstep(0.52, 0.80, v_world_normal.y + mid_n * 0.22) * (1.0 - sand_w);
	moss_rock = mix(moss_rock, mix(grass_color_a, autumn_color_a, autumn_w) * 0.82, cliff_moss * 0.45);
	vec3 desert_rock = mix(desert_cliff_a, desert_cliff_b, crevice);
	vec3 rock_col = mix(moss_rock, desert_rock, sand_w);
	// High perimeter mountain peaks blend into slate-frost alpine summits
	float alpine_w = smoothstep(26.0, 56.0, v_world_pos.y + (macro_n - 0.5) * 10.0) * (1.0 - sand_w * 0.65);
	rock_col = mix(rock_col, alpine_peak_col, alpine_w * 0.58);
	ground = mix(ground, rock_col, rock_mask);

	// 7. Soft Rolling Cloud-Dapple Shadows drifting gently across the open world
	vec2 cloud_uv = xz * 0.0085 + vec2(TIME * 0.011, TIME * 0.0055);
	float cloud_dapple = smoothstep(0.46, 0.78, fbm(cloud_uv));
	ground *= mix(1.0, 0.84, cloud_dapple);

	// 8. Procedural HD Micro-Normal Perturbation & Crevice AO
	float dist_fade = 1.0 - smoothstep(48.0, 150.0, length(CAMERA_POSITION_WORLD - v_world_pos));
	float micro_ao = 1.0;
	if (!is_horizon_backdrop && dist_fade > 0.01) {
		float eps = 0.085;
		float h0 = micro_height(xz, v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hx = micro_height(xz + vec2(eps, 0.0), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hz = micro_height(xz + vec2(0.0, eps), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float bump_strength = mix(0.32, 0.84, max(rock_mask, sand_w * 0.65)) * dist_fade;
		vec3 world_bump = normalize(v_world_normal + vec3((h0 - hx) * bump_strength, 0.0, (h0 - hz) * bump_strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
		micro_ao = mix(1.0, mix(0.84, 1.04, h0), dist_fade * 0.7);
	}

	ALBEDO = ground;
	AO = clamp(micro_ao * mix(1.0, mix(0.76, 1.0, crevice), rock_mask), 0.55, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(mix(mix(0.90, 0.78, dirt_w), 0.74, rock_mask) - sand_w * sand_sparkle * 0.45, 0.25, 0.94);
	SPECULAR = mix(0.10, 0.24, rock_mask) + sand_w * sand_sparkle * 0.35;
}
