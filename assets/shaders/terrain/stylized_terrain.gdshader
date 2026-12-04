shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Ultra-Crisp HD Stylized Multi-Biome Terrain Shader (Zero Square Tile Artifacts!).
// Features:
// - True triangular-lattice 2D Simplex gradient noise + 37-deg rotated FBM octaves (zero grid squares!)
// - Per-pixel analytical winding dirt roads (eliminates 2m vertex-quad jagged borders!)
// - Organic packed earth, fine silt micro-grain & rounded Voronoi gravel pebbles on dirt trails
// - 4 distinct biome palettes (Emerald Meadow, Amber Autumn, Sunbleached Desert, Shadowed Twisted Grove)
// - Rolling sky-cloud dapple shadows, mossy cliff ledges, alpine rim peaks, and high-res micro-normals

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

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_weights;

// True 2D Simplex Gradient Noise (Ashima / Gustavson triangular lattice -> ZERO square grid artifacts!)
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

// Rotated multi-octave Simplex FBM (every octave rotates ~37 deg so ZERO grid alignment can ever appear!)
float fbm_rot(vec2 p) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * snoise(p);
		p = rot * p * 2.04 + vec2(17.3, 9.2);
		amp *= 0.5;
	}
	return v;
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Organic rounded Voronoi pebbles for crisp HD dirt roads & rocky crevices!
// Returns vec2(rounded_pebble_height, cell_id_random)
vec2 voronoi_pebble(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float min_d = 8.0;
	float cell_id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + (0.12 + 0.76 * o) - f;
			float d = dot(r, r);
			if (d < min_d) {
				min_d = d;
				cell_id = o.x;
			}
		}
	}
	float dist = sqrt(min_d);
	float dome = smoothstep(0.46, 0.10, dist);
	return vec2(dome, cell_id);
}

// Exact per-pixel analytical winding road distance (matches StylizedTerrain.get_trail_mask!)
float eval_road_mask(vec2 xz, float edge_warp) {
	float half_w = is_open_world ? 3.85 : 2.55;
	float ns_center = is_open_world
		? (sin(xz.y * 0.011) * 32.0 + cos(xz.y * 0.0055) * 16.0)
		: (sin(xz.y * 0.12) * 3.0 + cos(xz.y * 0.055) * 1.6);
	float ns_dist = abs(xz.x - ns_center) + edge_warp;
	float ns_mask = 1.0 - smoothstep(half_w * 0.42, half_w, ns_dist);
	if (!is_open_world) {
		return clamp(ns_mask, 0.0, 1.0);
	}
	float ew_center = sin(xz.x * 0.010 + 1.2) * 28.0 + cos(xz.x * 0.0048) * 12.0;
	float ew_dist = abs(xz.y - ew_center) + edge_warp;
	float ew_mask = 1.0 - smoothstep(half_w * 0.42, half_w, ew_dist);
	return clamp(max(ns_mask, ew_mask), 0.0, 1.0);
}

// High-frequency isotropic HD micro-height field (Simplex + Voronoi pebbles, zero squares!)
float micro_height(vec2 xz, float y_coord, float dirt_w, float sand_w, float rock_w) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	// Organic grass-blade turf detail
	float grass_grain = snoise(xz * 2.8) * 0.55 + snoise((rot * xz) * 7.8) * 0.45;

	// HD Packed Earth: organic soil clods + fine silt + embedded rounded pebbles
	vec2 peb = voronoi_pebble(xz * 2.6 + vec2(3.1, 1.7));
	float pebble_mask = smoothstep(0.55, 0.90, peb.y); // ~35% of cells carry an embedded stone
	float soil_fine = snoise(xz * 4.2) * 0.45 + snoise((rot * xz) * 11.5) * 0.35 + snoise(xz * 24.0) * 0.20;
	float dirt_grain = clamp(soil_fine * 0.72 + peb.x * pebble_mask * 0.65, 0.0, 1.0);

	// Wind-swept stylized desert sand ripples + fine dune silt
	float ripple_warp = fbm_rot(xz * 0.14) * 5.0;
	float sand_ripple = sin(xz.x * 1.55 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	float sand_detail = sand_ripple * 0.78 + snoise(xz * 12.0) * 0.22;

	// Layered fractured cliff rock strata
	float strata = sin(y_coord * 2.5 + fbm_rot(xz * 0.22) * 4.8) * 0.5 + 0.5;
	float rock_crag = fbm_rot(xz * 0.85 + vec2(y_coord * 0.48)) * 0.60 + strata * 0.40;

	float h = mix(grass_grain, sand_detail, sand_w);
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
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));

	// Smooth domain-warped organic Simplex noise (100% square-free at all distances!)
	vec2 warp_v = vec2(snoise(xz * 0.08), snoise(xz * 0.08 + vec2(31.7, 14.2))) - 0.5;
	float macro_n = fbm_rot(xz * 0.045 + warp_v * 0.65);
	float mid_n = fbm_rot((rot * xz) * 0.24 + warp_v * 0.35);
	float fine_n = snoise(xz * 2.6) * 0.52 + snoise((rot * xz) * 7.5) * 0.30 + snoise(xz * 18.0) * 0.18;
	float patch_n = smoothstep(0.22, 0.78, macro_n * 0.65 + mid_n * 0.35);

	// 1. Emerald Meadow Grass
	vec3 col_grass = mix(grass_color_a, grass_color_b, patch_n);
	col_grass = mix(grass_dark, col_grass, smoothstep(0.16, 0.84, fine_n * 0.48 + mid_n * 0.52));

	// 2. Shadowed Twisted Grove Mossy Soil (smoothly enters north of z = -115 in open world)
	float grove_z = is_open_world ? smoothstep(-95.0, -155.0, v_world_pos.z) : 0.0;
	float grove_x = 1.0 - smoothstep(145.0, 225.0, abs(v_world_pos.x));
	float grove_w = clamp(grove_z * grove_x, 0.0, 1.0);
	vec3 col_grove = mix(grove_color_a, grove_color_b, patch_n);
	col_grove = mix(grove_dark, col_grove, smoothstep(0.20, 0.85, fine_n * 0.5 + mid_n * 0.5));
	col_grass = mix(col_grass, col_grove, grove_w);

	// 3. Amber Autumn Grass
	vec3 col_autumn = mix(autumn_color_a, autumn_color_b, patch_n);
	col_autumn = mix(autumn_dark, col_autumn, smoothstep(0.18, 0.85, fine_n * 0.5 + mid_n * 0.5));

	// 4. True HD Packed Dirt Trail (organic soil tones + fine grit + embedded rounded Voronoi pebbles!)
	vec2 peb_large = voronoi_pebble(xz * 2.6 + vec2(3.1, 1.7));
	vec2 peb_small = voronoi_pebble((rot * xz) * 6.8 + vec2(11.4, 5.9));
	float has_peb_l = smoothstep(0.56, 0.88, peb_large.y) * peb_large.x;
	float has_peb_s = smoothstep(0.52, 0.86, peb_small.y) * peb_small.x;
	float soil_mottle = smoothstep(0.22, 0.80, mid_n * 0.52 + fine_n * 0.48);
	vec3 col_dirt = mix(dirt_color_a, dirt_color_b, soil_mottle);
	// Darken tiny crevices around pebbles & highlight smooth pebble tops
	col_dirt *= mix(1.0, 0.84, smoothstep(0.05, 0.35, has_peb_l) * (1.0 - smoothstep(0.35, 0.78, has_peb_l)));
	vec3 stone_tint = mix(dirt_pebble_col * 0.86, dirt_pebble_col * 1.12, peb_large.y);
	col_dirt = mix(col_dirt, stone_tint, clamp(has_peb_l * 0.65 + has_peb_s * 0.38, 0.0, 0.78));
	// Extra crisp soil micro-grit contrast
	col_dirt *= mix(0.92, 1.07, snoise(xz * 19.0));

	// 5. Wind-Rippled Desert Sand + subtle quartz sparkle
	float ripple_warp = fbm_rot(xz * 0.14) * 5.0;
	float sand_ripple = sin(xz.x * 1.55 + xz.y * 0.55 + ripple_warp) * 0.5 + 0.5;
	vec3 col_sand = mix(sand_color_a, sand_color_b, clamp(sand_ripple * 0.56 + macro_n * 0.44, 0.0, 1.0));
	float sand_sparkle = smoothstep(0.94, 0.99, snoise(xz * 24.0 + vec2(2.3, 7.1)));

	float autumn_w = clamp(v_weights.g, 0.0, 1.0);
	float sand_w = clamp(v_weights.b, 0.0, 1.0);

	vec3 ground = mix(col_grass, col_autumn, autumn_w);
	ground = mix(ground, col_sand, sand_w);

	// Per-pixel organic road edge (completely removes 2m vertex-quad square stairsteps!)
	float road_edge_warp = (mid_n - 0.5) * 1.35 + (fine_n - 0.5) * 0.45;
	float road_px = eval_road_mask(xz, road_edge_warp);
	float dirt_w = smoothstep(0.10, 0.72, road_px) * (1.0 - sand_w * 0.55);
	// Slightly warmer/brighter worn center path, deeper earthy shoulders where grass meets dirt
	float road_shoulder = smoothstep(0.08, 0.45, dirt_w) * (1.0 - smoothstep(0.55, 0.92, dirt_w));
	col_dirt = mix(col_dirt, col_dirt * 0.86, road_shoulder * 0.55);
	ground = mix(ground, col_dirt, dirt_w);

	// 6. Stratified Cliff Rock + Mossy Upper Ledges + High Alpine Rim Peaks
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.15, 0.34, slope + (macro_n - 0.5) * 0.09);
	float strata = sin(v_world_pos.y * 2.5 + macro_n * 5.0) * 0.5 + 0.5;
	float crevice = smoothstep(0.12, 0.82, strata * 0.62 + fine_n * 0.38);
	vec3 moss_rock = mix(cliff_color_a, cliff_color_b, crevice);
	float cliff_moss = smoothstep(0.52, 0.80, v_world_normal.y + mid_n * 0.22) * (1.0 - sand_w);
	moss_rock = mix(moss_rock, mix(grass_color_a, autumn_color_a, autumn_w) * 0.82, cliff_moss * 0.45);
	vec3 desert_rock = mix(desert_cliff_a, desert_cliff_b, crevice);
	vec3 rock_col = mix(moss_rock, desert_rock, sand_w);
	float alpine_w = smoothstep(26.0, 56.0, v_world_pos.y + (macro_n - 0.5) * 10.0) * (1.0 - sand_w * 0.65);
	rock_col = mix(rock_col, alpine_peak_col, alpine_w * 0.58);
	ground = mix(ground, rock_col, rock_mask);

	// 7. Soft Rolling Cloud-Dapple Shadows drifting gently across the open world
	vec2 cloud_uv = xz * 0.0075 + vec2(TIME * 0.009, TIME * 0.0045);
	float cloud_dapple = smoothstep(0.46, 0.78, fbm_rot(cloud_uv));
	ground *= mix(1.0, 0.85, cloud_dapple);

	// 8. High-Res Isotropic Micro-Normal Perturbation & Crevice AO (sharp right up to boots!)
	float dist_fade = 1.0 - smoothstep(42.0, 140.0, length(CAMERA_POSITION_WORLD - v_world_pos));
	float micro_ao = 1.0;
	if (!is_horizon_backdrop && dist_fade > 0.01) {
		float eps = 0.045;
		float h0 = micro_height(xz, v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hx = micro_height(xz + vec2(eps, 0.0), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float hz = micro_height(xz + vec2(0.0, eps), v_world_pos.y, dirt_w, sand_w, rock_mask);
		float bump_strength = mix(0.38, 0.92, max(rock_mask, max(dirt_w * 0.82, sand_w * 0.65))) * dist_fade;
		vec3 world_bump = normalize(v_world_normal + vec3((h0 - hx) * bump_strength, 0.0, (h0 - hz) * bump_strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(world_bump, 0.0)).xyz);
		micro_ao = mix(1.0, mix(0.82, 1.05, h0), dist_fade * 0.75);
	}

	ALBEDO = ground;
	AO = clamp(micro_ao * mix(1.0, mix(0.76, 1.0, crevice), rock_mask), 0.55, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(mix(mix(0.90, 0.76, dirt_w), 0.74, rock_mask) - sand_w * sand_sparkle * 0.45, 0.25, 0.94);
	SPECULAR = mix(0.10, 0.24, rock_mask) + dirt_w * has_peb_l * 0.14 + sand_w * sand_sparkle * 0.35;
}
