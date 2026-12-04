shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;
// Two-tone sunlit stylized foliage shader with gentle wind sway.
// Reads alpha cutout from the glTF's existing leaf texture so any tree/bush/grass
// can be styled into vibrant Ghibli/BotW emerald green, autumn orange, or golden grass!

uniform sampler2D leaf_texture : source_color, filter_linear_mipmap;
uniform vec3 color_bottom : source_color = vec3(0.22, 0.56, 0.14);
uniform vec3 color_top : source_color = vec3(0.62, 0.88, 0.22);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.08;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.6;
uniform bool use_alpha_mask = true;

varying float v_height_grad;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * wind_speed + world_pos.x * 0.7 + world_pos.z * 0.5) * wind_strength;
	float height_factor = clamp(VERTEX.y * 0.45, 0.0, 1.0);
	VERTEX.x += sway * height_factor;
	VERTEX.z += cos(TIME * wind_speed * 0.8 + world_pos.z * 0.6) * wind_strength * 0.5 * height_factor;
	v_height_grad = clamp(UV.y * 0.4 + height_factor * 0.75, 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(leaf_texture, UV);
	if (use_alpha_mask) {
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	}
	vec3 col = mix(color_bottom, color_top, v_height_grad);
	ALBEDO = col;
	ROUGHNESS = 0.88;
	SPECULAR = 0.06;
	BACKLIGHT = col * 0.14;
}
