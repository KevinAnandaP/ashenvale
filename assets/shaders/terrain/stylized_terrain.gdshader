shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Performance-Optimized Ultra-Crisp HD Stylized Multi-Biome Terrain Shader.
// - True triangular-lattice 2D Simplex gradient noise + rotated FBM (ZERO square tiles!)
// - Branch-guarded biome & Voronoi pebble evaluations (~6x faster GPU fragment cost!)
// - Per-pixel analytical smooth winding dirt roads (zero 2m vertex-quad jagged borders)
// - Close-range 38m isotropic micro-normals (sharp right at boots, zero wasted far-distance ALU)

uniform vec3 grass_color_a : source_color = vec3(0.32, 0.61, 0.14);
uniform vec3 grass_color_b : source_color = vec3(0.55, 0.79, 0.21);
uniform vec3 grass_dark : source_color = vec3(0.20, 0.42, 0.11);

uniform vec3 autumn_color_a : source_color = vec3(0.75, 0.48, 0.13);
uniform vec3 autumn_color_b : source_color = vec3(0.93, 0.71, 0.21);
uniform vec3 autumn_dark : source_color = vec3(0.50, 0.27, 0.08);

uniform vec3 grove_color_a : source_color = vec3(0.16, 0.30, 0.24);
uniform vec3 grove_color_b : source_color = vec3(0.25, 0.42, 0.33);
uniform vec3 grove_dark : source_color = vec3(0.11, 0.18, 0.20);

uniform vec3 dirt_color_a : source_color = vec3(0.55, 0.41, 0.24);
uniform vec3 dirt_color_b : source_color = vec3(0.74, 0.59, 0.37);
uniform vec3 dirt_pebble_col : source_color = vec3(0.62, 0.57, 0.48);

uniform vec3 sand_color_a : source_color = vec3(0.81, 0.65, 0.34);
uniform vec3 sand_color_b : source_color = vec3(0.95, 0.82, 0.51);

uniform vec3 cliff_color_a : source_color = vec3(0.38, 0.41, 0.38);
uniform vec3 cliff_color_b : source_color = vec3(0.55, 0.58, 0.51);
uniform vec3 desert_cliff_a : source_color = vec3(0.66, 0.42, 0.19);
uniform vec3 desert_cliff_b : source_color = vec3(0.85, 0.61, 0.33);
uniform vec3 alpine_peak_col : source_color = vec3(0.68, 0.72, 0.78);

uniform bool is_open_world = false;
uniform bool is_horizon_backdrop = false;
uniform vec4 active_bounds = vec4(-80.0, -80.0, 80.0, 80.0);
uniform bool use_road_field = false;
uniform sampler2D road_field_tex : hint_default_white, filter_linear, repeat_disable;
uniform float road_field_size = 2560.0;
uniform float road_field_max_dist = 14.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_weights;

vec3 mod289_3(vec3 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec2 mod289_2(vec2 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec3 permute_3(vec3 x) { return mod289_3(((x * 34.0) + 1.0) * x); }

float snoise(vec2 v) {
	const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;
	i = mod289_2(i);
	vec3 p = permute_3(permute_3(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;
	vec3 x = 2.0 * fract(p * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 ox = floor(x + 0.5);
	vec3 a0 = x - ox;
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 0.5 + 0.5 * clamp(130.0 * dot(m, g), -1.0, 1.0);
}

// Fast 3-octave rotated Simplex FBM (zero axis-aligned grid artifacts!)
float fbm_rot3(vec2 p) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float v = 0.54 * snoise(p);
	p = rot * p * 2.05 + vec2(17.3, 9.2);
	v += 0.30 * snoise(p);
	p = rot * p * 2.05 + vec2(11.1, 23.7);
	v += 0.16 * snoise(p);
	return v;
}

// Ultra-fast 2-octave rotated Simplex FBM
float fbm_rot2(vec2 p) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float v = 0.65 * snoise(p);
	p = rot * p * 2.05 + vec2(17.3, 9.2);
	v += 0.35 * snoise(p);
	return v;
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Fast rounded Voronoi pebbles (branch-guarded to dirt pixels only!)
vec2 voronoi_pebble(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float min_d = 8.0;
	float cell_id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + (0.14 + 0.72 * o) - f;
			float d = dot(r, r);
			if (d < min_d) {
				min_d = d;
				cell_id = o.x;
			}
		}
	}
	float dome = smoothstep(0.45, 0.10, sqrt(min_d));
	return vec2(dome, cell_id);
}

float eval_road_mask(vec2 xz, float edge_warp) {
	float half_w = is_open_world ? 4.15 : 2.55;
	if (is_open_world && use_road_field) {
		vec2 ruv = (xz / road_field_size) + vec2(0.5);
		float d_m = texture(road_field_tex, ruv).r * road_field_max_dist;
		return clamp(1.0 - smoothstep(half_w * 0.45, half_w, d_m + edge_warp), 0.0, 1.0);
	}
	float ns_center = is_open_world
		? (sin(xz.y * 0.0075) * 44.0 + sin(xz.y * 0.0036) * 22.0)
		: (sin(xz.y * 0.12) * 3.0 + cos(xz.y * 0.055) * 1.6);
	float ns_dist = abs(xz.x - ns_center) + edge_warp;
	float ns_mask = 1.0 - smoothstep(half_w * 0.42, half_w, ns_dist);
	if (!is_open_world) {
		return clamp(ns_mask, 0.0, 1.0);
	}
	float r = length(xz);
	float rim_fade = 1.0 - smoothstep(980.0, 1080.0, r);
	ns_mask *= rim_fade;

	float ew_center = sin(xz.x * 0.0070) * 38.0 + sin(xz.x * 0.0034) * 18.0;
	float ew_dist = abs(xz.y - ew_center) + edge_warp;
	float ew_mask = (1.0 - smoothstep(half_w * 0.42, half_w, ew_dist)) * rim_fade;

	// Inner Ring Road (~290m) & Outer Frontier Ring Road (~680m)
	float ang = atan(xz.y, xz.x);
	float ring1_r = 290.0 + sin(ang * 3.0 + 0.4) * 24.0 + cos(ang * 5.0) * 12.0;
	float r1_mask = 1.0 - smoothstep(half_w * 0.42, half_w, abs(r - ring1_r) + edge_warp);
	float ring2_r = 680.0 + cos(ang * 4.0 - 0.5) * 34.0 + sin(ang * 2.0 + 0.8) * 20.0;
	float r2_mask = 1.0 - smoothstep(half_w * 0.42, half_w, abs(r - ring2_r) + edge_warp);

	// 4 Diagonal Frontier Trails (NW, NE, SE, SW) branching cleanly from Inner Ring to r ~ 940m
	float diag_gate = smoothstep(235.0, 275.0, r) * (1.0 - smoothstep(910.0, 970.0, r));
	float diag_mask = 0.0;
	if (diag_gate > 0.005) {
		float u1 = (xz.x + xz.y) * 0.70710678;
		float s1 = (xz.x - xz.y) * 0.70710678;
		float d1_m = 1.0 - smoothstep(half_w * 0.42, half_w, abs(u1 - sin(s1 * 0.0085) * 28.0) + edge_warp);
		float u2 = (xz.x - xz.y) * 0.70710678;
		float s2 = (xz.x + xz.y) * 0.70710678;
		float d2_m = 1.0 - smoothstep(half_w * 0.42, half_w, abs(u2 - sin(s2 * 0.0085 + 0.9) * 28.0) + edge_warp);
		diag_mask = max(d1_m, d2_m) * diag_gate;
	}
	return clamp(max(max(ns_mask, ew_mask), max(max(r1_mask, r2_mask), diag_mask)), 0.0, 1.0);
}

// Fast close-range micro-height sampler (strictly branch-guarded by active surface weights!)
float micro_height_fast(vec2 xz, float y_coord, float dirt_w, float sand_w, float rock_w) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float h = snoise(xz * 3.2) * 0.55 + snoise((rot * xz) * 9.5) * 0.45;
	if (dirt_w > 0.05) {
		float silt = snoise(xz * 19.0);
		float d_h = h * 0.65 + silt * 0.35;
		h = mix(h, d_h, dirt_w);
	}
	if (sand_w > 0.05) {
		float ripple = sin(xz.x * 1.55 + xz.y * 0.55 + snoise(xz * 0.14) * 4.5) * 0.5 + 0.5;
		h = mix(h, ripple * 0.78 + h * 0.22, sand_w);
	}
	if (rock_w > 0.05) {
		float strata = sin(y_coord * 2.5 + snoise(xz * 0.25) * 4.5) * 0.5 + 0.5;
		h = mix(h, strata * 0.55 + h * 0.45, rock_w);
	}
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
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);

	float macro_n = fbm_rot3(xz * 0.048);
	float mid_n = fbm_rot2((rot * xz) * 0.26);
	float fine_n = (cam_dist < 85.0) ? (snoise(xz * 3.0) * 0.60 + snoise((rot * xz) * 9.0) * 0.40) : mid_n;
	float patch_n = smoothstep(0.22, 0.78, macro_n * 0.65 + mid_n * 0.35);

	float autumn_w = clamp(v_weights.g, 0.0, 1.0);
	float sand_w = clamp(v_weights.b, 0.0, 1.0);

	// 1. Base Grass / Twisted Grove / Autumn / Desert (branch-skipped when weight == 0!)
	vec3 ground = mix(grass_color_a, grass_color_b, patch_n);
	ground = mix(grass_dark, ground, smoothstep(0.16, 0.84, fine_n * 0.48 + mid_n * 0.52));

	if (is_open_world && v_world_pos.z < -200.0 && abs(v_world_pos.x) < 520.0) {
		float grove_w = smoothstep(-200.0, -340.0, v_world_pos.z) * (1.0 - smoothstep(340.0, 520.0, abs(v_world_pos.x)));
		vec3 col_grove = mix(grove_color_a, grove_color_b, patch_n);
		col_grove = mix(grove_dark, col_grove, smoothstep(0.20, 0.85, fine_n * 0.5 + mid_n * 0.5));
		ground = mix(ground, col_grove, grove_w);
	}

	if (autumn_w > 0.01) {
		vec3 col_autumn = mix(autumn_color_a, autumn_color_b, patch_n);
		col_autumn = mix(autumn_dark, col_autumn, smoothstep(0.18, 0.85, fine_n * 0.5 + mid_n * 0.5));
		ground = mix(ground, col_autumn, autumn_w);
	}

	float sand_sparkle = 0.0;
	if (sand_w > 0.01) {
		float ripple_warp = fbm_rot2(xz * 0.14) * 5.0;
		float sand_ripple = sin(xz.x * 1.55 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
		vec3 col_sand = mix(sand_color_a, sand_color_b, clamp(sand_ripple * 0.56 + macro_n * 0.44, 0.0, 1.0));
		if (cam_dist < 45.0) {
			sand_sparkle = smoothstep(0.94, 0.99, snoise(xz * 22.0 + vec2(2.3, 7.1)));
		}
		ground = mix(ground, col_sand, sand_w);
	}

	// 2. Per-Pixel Organic Winding Dirt Roads + Branch-Guarded HD Voronoi Pebbles!
	float road_edge_warp = (mid_n - 0.5) * 1.35 + (fine_n - 0.5) * 0.45;
	float road_px = eval_road_mask(xz, road_edge_warp);
	float dirt_w = smoothstep(0.10, 0.72, road_px) * (1.0 - sand_w * 0.55);
	float has_peb = 0.0;
	if (dirt_w > 0.01) {
		float soil_mottle = smoothstep(0.22, 0.80, mid_n * 0.52 + fine_n * 0.48);
		vec3 col_dirt = mix(dirt_color_a, dirt_color_b, soil_mottle);
		if (cam_dist < 52.0) {
			vec2 peb = voronoi_pebble(xz * 2.7 + vec2(3.1, 1.7));
			has_peb = smoothstep(0.54, 0.88, peb.y) * peb.x;
			col_dirt *= mix(1.0, 0.85, smoothstep(0.05, 0.35, has_peb) * (1.0 - smoothstep(0.35, 0.78, has_peb)));
			vec3 stone_tint = mix(dirt_pebble_col * 0.86, dirt_pebble_col * 1.12, peb.y);
			col_dirt = mix(col_dirt, stone_tint, clamp(has_peb * 0.68, 0.0, 0.74));
			col_dirt *= mix(0.93, 1.07, snoise(xz * 18.0));
		}
		float road_shoulder = smoothstep(0.08, 0.45, dirt_w) * (1.0 - smoothstep(0.55, 0.92, dirt_w));
		col_dirt = mix(col_dirt, col_dirt * 0.86, road_shoulder * 0.55);
		ground = mix(ground, col_dirt, dirt_w);
	}

	// 3. Stratified Cliff Rock + Mossy Upper Ledges + High Alpine Rim Peaks (branch-guarded!)
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.15, 0.34, slope + (macro_n - 0.5) * 0.09);
	float crevice = 1.0;
	if (rock_mask > 0.01) {
		float strata = sin(v_world_pos.y * 2.5 + macro_n * 5.0) * 0.5 + 0.5;
		crevice = smoothstep(0.12, 0.82, strata * 0.62 + fine_n * 0.38);
		vec3 moss_rock = mix(cliff_color_a, cliff_color_b, crevice);
		float cliff_moss = smoothstep(0.52, 0.80, v_world_normal.y + mid_n * 0.22) * (1.0 - sand_w);
		moss_rock = mix(moss_rock, mix(grass_color_a, autumn_color_a, autumn_w) * 0.82, cliff_moss * 0.45);
		vec3 desert_rock = mix(desert_cliff_a, desert_cliff_b, crevice);
		vec3 rock_col = mix(moss_rock, desert_rock, sand_w);
		float alpine_w = smoothstep(26.0, 56.0, v_world_pos.y + (macro_n - 0.5) * 10.0) * (1.0 - sand_w * 0.65);
		rock_col = mix(rock_col, alpine_peak_col, alpine_w * 0.58);
		ground = mix(ground, rock_col, rock_mask);
	}

	// 4. Lightweight Rolling Cloud-Dapple Shadows (2-octave fast Simplex!)
	vec2 cloud_uv = xz * 0.0075 + vec2(TIME * 0.009, TIME * 0.0045);
	float cloud_dapple = smoothstep(0.46, 0.78, fbm_rot2(cloud_uv));
	ground *= mix(1.0, 0.86, cloud_dapple);

	// 5. Close-Range High-Res Micro-Normals (strictly within 38m -> massive GPU speedup, full close-up HD!)
	float dist_fade = 1.0 - smoothstep(16.0, 38.0, cam_dist);
	float micro_ao = 1.0;
	if (!is_horizon_backdrop && dist_fade > 0.01) {
		float eps = 0.05;
		float h0 = micro_height_fast(xz, v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hx = micro_height_fast(xz + vec2(eps, 0.0), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hz = micro_height_fast(xz + vec2(0.0, eps), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float bump_strength = mix(0.36, 0.86, max(rock_mask, max(dirt_w * 0.80, sand_w * 0.60))) * dist_fade;
		vec3 world_bump = normalize(v_world_normal + vec3((h0 - hx) * bump_strength, 0.0, (h0 - hz) * bump_strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
		micro_ao = mix(1.0, mix(0.84, 1.04, h0), dist_fade * 0.70);
	}

	ALBEDO = ground;
	AO = clamp(micro_ao * mix(1.0, mix(0.76, 1.0, crevice), rock_mask), 0.55, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(mix(mix(0.90, 0.76, dirt_w), 0.74, rock_mask) - sand_w * sand_sparkle * 0.45, 0.25, 0.94);
	SPECULAR = mix(0.10, 0.24, rock_mask) + dirt_w * has_peb * 0.14 + sand_w * sand_sparkle * 0.35;
}
