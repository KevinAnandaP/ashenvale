shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Stylized multi-biome terrain shader inspired by Stylized Nature MegaKit (Ghibli / BotW look).
// Vertex COLOR channels drive biome & path masks:
//   COLOR.r = dirt trail weight (0..1)
//   COLOR.g = autumn golden grass weight (0..1)
//   COLOR.b = desert sand weight (0..1)

uniform vec3 grass_color_a : source_color = vec3(0.38, 0.67, 0.16);
uniform vec3 grass_color_b : source_color = vec3(0.56, 0.79, 0.21);
uniform vec3 autumn_color_a : source_color = vec3(0.80, 0.56, 0.15);
uniform vec3 autumn_color_b : source_color = vec3(0.92, 0.72, 0.24);
uniform vec3 dirt_color_a : source_color = vec3(0.68, 0.53, 0.30);
uniform vec3 dirt_color_b : source_color = vec3(0.79, 0.65, 0.40);
uniform vec3 sand_color_a : source_color = vec3(0.84, 0.69, 0.37);
uniform vec3 sand_color_b : source_color = vec3(0.93, 0.80, 0.49);
uniform vec3 cliff_color : source_color = vec3(0.49, 0.52, 0.46);
uniform vec3 desert_cliff_color : source_color = vec3(0.76, 0.54, 0.26);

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
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.13;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_weights = COLOR;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float macro_n = fbm(xz * 0.09);
	float detail_n = fbm(xz * 0.42);
	float patch_n = smoothstep(0.28, 0.72, macro_n * 0.7 + detail_n * 0.3);

	vec3 col_grass = mix(grass_color_a, grass_color_b, patch_n);
	vec3 col_autumn = mix(autumn_color_a, autumn_color_b, patch_n);
	vec3 col_dirt = mix(dirt_color_a, dirt_color_b, detail_n);
	vec3 col_sand = mix(sand_color_a, sand_color_b, smoothstep(0.2, 0.8, fbm(xz * vec2(0.14, 0.38))));

	// Blend Meadow -> Autumn -> Desert Sand
	vec3 ground = mix(col_grass, col_autumn, clamp(v_weights.g, 0.0, 1.0));
	ground = mix(ground, col_sand, clamp(v_weights.b, 0.0, 1.0));

	// Carve winding dirt trail with soft organic edges
	float path_edge = smoothstep(0.18, 0.78, v_weights.r + (detail_n - 0.5) * 0.25);
	ground = mix(ground, col_dirt, path_edge * (1.0 - v_weights.b * 0.5));

	// Steep slopes reveal stylized cliff rock
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.16, 0.36, slope + (macro_n - 0.5) * 0.08);
	vec3 rock_col = mix(cliff_color, desert_cliff_color, clamp(v_weights.b, 0.0, 1.0));
	ground = mix(ground, rock_col, rock_mask);

	ALBEDO = ground;
	ROUGHNESS = mix(0.92, 0.84, path_edge);
	SPECULAR = 0.12;
}
