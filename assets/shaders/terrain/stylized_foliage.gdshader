shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;
// Upgraded Living Wind-Wave Stylized Foliage Shader.
// Features:
// - Traveling world-space wind gust waves + fine high-frequency leaf flutter
// - Per-instance organic color/hue variation so forests & meadows feel lush and hand-painted
// - Grounded base-to-tip AO depth shading so grass & canopies never look flat or pasted on
// - Subtle tip translucency (BACKLIGHT) that glows warmly in sunlight while staying dark at night

uniform sampler2D leaf_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 color_bottom : source_color = vec3(0.22, 0.56, 0.14);
uniform vec3 color_top : source_color = vec3(0.62, 0.88, 0.22);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.08;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.6;
uniform bool use_alpha_mask = true;

varying float v_height_grad;
varying float v_instance_var;
varying float v_gust_shimmer;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 inst_origin = MODEL_MATRIX[3].xyz;
	v_instance_var = hash12(floor(inst_origin.xz * 0.65));

	// Traveling rolling wind gust wave across the meadow + local leaf flutter
	float gust_phase = dot(world_pos.xz, vec2(0.11, 0.07)) - TIME * (wind_speed * 0.95);
	float gust_wave = sin(gust_phase) * 0.65 + sin(gust_phase * 2.1 + 1.3) * 0.35;
	float flutter = sin(TIME * (wind_speed * 2.4) + world_pos.x * 2.3 + world_pos.z * 1.9) * 0.22;

	float height_factor = clamp(VERTEX.y * 0.45, 0.0, 1.0);
	float bend = (gust_wave + flutter) * wind_strength * height_factor;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.55 + cos(TIME * wind_speed * 0.9 + world_pos.z * 0.7) * wind_strength * 0.28 * height_factor;
	VERTEX.y -= abs(bend) * 0.16;

	v_height_grad = clamp(UV.y * 0.35 + height_factor * 0.78, 0.0, 1.0);
	v_gust_shimmer = smoothstep(0.25, 0.95, gust_wave) * height_factor;
}

void fragment() {
	vec4 tex = texture(leaf_texture, UV);
	if (use_alpha_mask) {
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	}

	// Organic per-cluster warmth & lightness variation (prevents repetitive stamped look!)
	vec3 var_tint = mix(vec3(0.90, 0.96, 0.92), vec3(1.10, 1.04, 0.92), v_instance_var);
	vec3 col = mix(color_bottom, color_top, v_height_grad) * var_tint;
	// Subtle bright breeze-crest shimmer when a wind wave rolls through sunlit grass/leaves
	col *= mix(1.0, 1.09, v_gust_shimmer * 0.55);

	ALBEDO = col;
	// Deepen shaded root/inner-canopy AO while sunlit tips stay crisp & vibrant
	AO = mix(0.54, 1.0, smoothstep(0.0, 0.75, v_height_grad));
	AO_LIGHT_AFFECT = 0.42;
	ROUGHNESS = 0.88;
	SPECULAR = 0.06;
	BACKLIGHT = col * (0.08 + v_height_grad * 0.11);
}
