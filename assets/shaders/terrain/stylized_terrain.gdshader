shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// HD Stylized Multi-Biome Terrain Shader (Ghibli / BotW stylized look).
// Vertex COLOR channels:
//   COLOR.r = dirt trail weight (0..1)
//   COLOR.g = autumn golden grass weight (0..1)
//   COLOR.b = desert sand weight (0..1)

uniform vec3 grass_color_a : source_color = vec3(0.34, 0.63, 0.14);
uniform vec3 grass_color_b : source_color = vec3(0.56, 0.80, 0.21);
uniform vec3 grass_dark : source_color = vec3(0.22, 0.45, 0.11);

uniform vec3 autumn_color_a : source_color = vec3(0.76, 0.50, 0.13);
uniform vec3 autumn_color_b : source_color = vec3(0.93, 0.72, 0.22);
uniform vec3 autumn_dark : source_color = vec3(0.54, 0.30, 0.09);

uniform vec3 dirt_color_a : source_color = vec3(0.62, 0.47, 0.26);
uniform vec3 dirt_color_b : source_color = vec3(0.79, 0.64, 0.39);

uniform vec3 sand_color_a : source_color = vec3(0.82, 0.66, 0.35);
uniform vec3 sand_color_b : source_color = vec3(0.95, 0.83, 0.52);

uniform vec3 cliff_color_a : source_color = vec3(0.42, 0.45, 0.41);
uniform vec3 cliff_color_b : source_color = vec3(0.58, 0.60, 0.53);
uniform vec3 desert_cliff_a : source_color = vec3(0.68, 0.44, 0.20);
uniform vec3 desert_cliff_b : source_color = vec3(0.86, 0.63, 0.34);

// Horizon cutout prevents the low-res distant horizon skirt from ever poking through active valleys!
uniform bool is_horizon_backdrop = false;
uniform vec4 active_bounds = vec4(-80.0, -80.0, 80.0, 80.0); // (min_x, min_z, max_x, max_z)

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

// Compute crisp procedural surface height field for stylized HD micro-normals!
float micro_height(vec2 xz, float y_coord, float dirt_w, float sand_w, float rock_w) {
	// Painterly grass strokes & tiny pebble flecks
	float grass_grain = value_noise(xz * vec2(3.8, 7.5)) * 0.55 + value_noise(xz * 14.0) * 0.45;
	// Packed dirt & fine stones
	float dirt_grain = value_noise(xz * 6.5) * 0.5 + value_noise(xz * 18.0) * 0.5;
	// Wind-swept stylized desert sand ripples
	float ripple_warp = fbm(xz * 0.16) * 5.0;
	float sand_ripple = sin(xz.x * 1.65 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	// Layered cliff rock strata
	float strata = sin(y_coord * 2.4 + fbm(xz * 0.25) * 4.5) * 0.5 + 0.5;
	float rock_crag = fbm(xz * 0.9 + vec2(y_coord * 0.5)) * 0.6 + strata * 0.4;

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
	float macro_n = fbm(xz * 0.065);
	float mid_n = fbm(xz * 0.35);
	float fine_n = value_noise(xz * 4.5) * 0.6 + value_noise(xz * 13.0) * 0.4;
	float patch_n = smoothstep(0.24, 0.76, macro_n * 0.68 + mid_n * 0.32);

	// 1. Emerald Meadow Grass (layered sunlit patches + painterly blade mottling)
	vec3 col_grass = mix(grass_color_a, grass_color_b, patch_n);
	col_grass = mix(grass_dark, col_grass, smoothstep(0.18, 0.85, fine_n * 0.5 + mid_n * 0.5));

	// 2. Amber Autumn Grass
	vec3 col_autumn = mix(autumn_color_a, autumn_color_b, patch_n);
	col_autumn = mix(autumn_dark, col_autumn, smoothstep(0.2, 0.85, fine_n * 0.5 + mid_n * 0.5));

	// 3. Sculpted Dirt Trail with warm pebble & edge grain
	float dirt_pebble = smoothstep(0.3, 0.78, value_noise(xz * 7.5) * 0.55 + mid_n * 0.45);
	vec3 col_dirt = mix(dirt_color_a, dirt_color_b, dirt_pebble);

	// 4. Wind-Rippled Desert Sand
	float ripple_warp = fbm(xz * 0.16) * 5.0;
	float sand_ripple = sin(xz.x * 1.65 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	vec3 col_sand = mix(sand_color_a, sand_color_b, clamp(sand_ripple * 0.55 + macro_n * 0.45, 0.0, 1.0));

	float autumn_w = clamp(v_weights.g, 0.0, 1.0);
	float sand_w = clamp(v_weights.b, 0.0, 1.0);

	vec3 ground = mix(col_grass, col_autumn, autumn_w);
	ground = mix(ground, col_sand, sand_w);

	float path_edge = smoothstep(0.18, 0.76, v_weights.r + (mid_n - 0.5) * 0.28);
	float dirt_w = path_edge * (1.0 - sand_w * 0.55);
	ground = mix(ground, col_dirt, dirt_w);

	// 5. Steep Slopes -> Stratified Stylized Cliff Rock
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.15, 0.34, slope + (macro_n - 0.5) * 0.09);
	float strata = sin(v_world_pos.y * 2.4 + macro_n * 5.0) * 0.5 + 0.5;
	vec3 moss_rock = mix(cliff_color_a, cliff_color_b, strata * 0.65 + fine_n * 0.35);
	vec3 desert_rock = mix(desert_cliff_a, desert_cliff_b, strata * 0.65 + fine_n * 0.35);
	vec3 rock_col = mix(moss_rock, desert_rock, sand_w);
	ground = mix(ground, rock_col, rock_mask);

	// 6. Procedural HD Surface Micro-Normal Perturbation (fades cleanly at long distance)
	float dist_fade = 1.0 - smoothstep(45.0, 140.0, length(CAMERA_POSITION_WORLD - v_world_pos));
	if (!is_horizon_backdrop && dist_fade > 0.01) {
		float eps = 0.09;
		float h0 = micro_height(xz, v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hx = micro_height(xz + vec2(eps, 0.0), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hz = micro_height(xz + vec2(0.0, eps), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float bump_strength = mix(0.28, 0.75, max(rock_mask, sand_w * 0.6)) * dist_fade;
		vec3 world_bump = normalize(v_world_normal + vec3((h0 - hx) * bump_strength, 0.0, (h0 - hz) * bump_strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
	}

	ALBEDO = ground;
	ROUGHNESS = mix(mix(0.90, 0.80, dirt_w), 0.76, rock_mask);
	SPECULAR = mix(0.10, 0.22, rock_mask);
}
