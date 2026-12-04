shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Stylized HD Forged Weapon & Shield PBR Shader for KayKit Weapons
// Automatically classifies Steel/Iron, Gold/Brass, Wood/Leather, and Arcane Gems
// from the palette albedo and adds triplanar hammered-metal / wood-grain micro-normals,
// crisp forged bevel sheen, rim highlights, and gentle gem bloom!

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metal_boost : hint_range(0.0, 1.0) = 1.0;
uniform float micro_detail_strength : hint_range(0.0, 1.5) = 0.55;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.34;
uniform float gem_emission_strength : hint_range(0.0, 4.0) = 1.35;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm_metal(vec3 p) {
	float v = 0.0;
	v += 0.55 * noise3d(p * 18.0);
	v += 0.30 * noise3d(p * 42.0);
	v += 0.15 * noise3d(p * 86.0);
	return v;
}

float fbm_wood(vec3 p) {
	// Elongated along Y (weapon shaft axis) for crisp carved wood grain
	vec3 q = vec3(p.x * 36.0, p.y * 6.5, p.z * 36.0);
	float ring = sin(q.x * 1.4 + noise3d(q * 0.8) * 3.2) * 0.5 + 0.5;
	float fine = noise3d(q * 2.4);
	return mix(ring, fine, 0.45);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 base_col = texture(albedo_tex, UV).rgb;

	// Classify material region cleanly from stylized swatch color
	float max_c = max(base_col.r, max(base_col.g, base_col.b));
	float min_c = min(base_col.r, min(base_col.g, base_col.b));
	float sat = (max_c > 0.001) ? ((max_c - min_c) / max_c) : 0.0;
	float luma = dot(base_col, vec3(0.299, 0.587, 0.114));

	// 1. Steel / Iron / Blued Steel: neutral grays or cool steel blues
	float cool_bias = clamp((base_col.b - base_col.r) * 2.8 + 0.5, 0.0, 1.0);
	float is_steel = clamp((1.0 - smoothstep(0.18, 0.42, sat)) + cool_bias * (1.0 - smoothstep(0.32, 0.62, sat)) * 0.65, 0.0, 1.0);

	// 2. Gold / Brass trim: warm bright yellow-amber
	float is_gold = smoothstep(0.35, 0.62, base_col.r) * smoothstep(0.24, 0.52, base_col.g) * (1.0 - smoothstep(0.28, 0.48, base_col.b)) * smoothstep(0.30, 0.55, sat);

	// 3. Arcane Gems / Enchanted Crystals: vivid high-saturation blues, cyans, magentas, rubies, emeralds
	float is_gem = smoothstep(0.64, 0.85, sat) * smoothstep(0.22, 0.45, max_c) * (1.0 - is_gold * 0.85);

	// 4. Wood / Leather handles: remaining warm earthy browns & tans
	float is_wood = clamp(1.0 - max(is_steel, max(is_gold, is_gem)), 0.0, 1.0);

	// Procedural micro-detail grain (forged hammer steel vs carved wood grain)
	float m_grain = fbm_metal(v_local_pos);
	float w_grain = fbm_wood(v_local_pos);
	float grain = mix(w_grain, m_grain, clamp(is_steel + is_gold, 0.0, 1.0));

	// Local-space 3D micro-bump normal gradient transformed cleanly into view space
	float eps = 0.004;
	float m_blend = clamp(is_steel + is_gold, 0.0, 1.0);
	float gx = mix(fbm_wood(v_local_pos + vec3(eps, 0.0, 0.0)), fbm_metal(v_local_pos + vec3(eps, 0.0, 0.0)), m_blend) - grain;
	float gy = mix(fbm_wood(v_local_pos + vec3(0.0, eps, 0.0)), fbm_metal(v_local_pos + vec3(0.0, eps, 0.0)), m_blend) - grain;
	float gz = mix(fbm_wood(v_local_pos + vec3(0.0, 0.0, eps)), fbm_metal(v_local_pos + vec3(0.0, 0.0, eps)), m_blend) - grain;
	vec3 view_bump = mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * vec3(gx, gy, gz));
	NORMAL = normalize(NORMAL - view_bump * micro_detail_strength * 2.2 * (1.0 - is_gem * 0.7));

	// Enrich albedo with fine forged patina / wood fiber contrast (never muddy!)
	float patina = mix(0.88, 1.12, grain);
	vec3 col = base_col * mix(1.0, patina, 0.34);

	// Subtle crisp forged blade edge shine using surface curvature / Fresnel
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	vec3 rim_tint = mix(vec3(0.95, 0.88, 0.76), vec3(0.82, 0.92, 1.0), is_steel);
	rim_tint = mix(rim_tint, vec3(1.0, 0.86, 0.45), is_gold);

	// Combine PBR channels
	float metal_val = clamp((is_steel * 0.72 + is_gold * 0.84 + is_wood * 0.03 + is_gem * 0.12) * metal_boost, 0.0, 0.90);
	float rough_val = clamp(
		is_steel * mix(0.20, 0.36, 1.0 - m_grain) +
		is_gold * mix(0.18, 0.30, 1.0 - m_grain) +
		is_wood * mix(0.62, 0.82, w_grain) +
		is_gem * 0.14,
		0.12, 0.88
	);

	// Slight luminance boost on steel highlights so blades catch sunlit bloom nicely
	col += rim_tint * fresnel * rim_strength * (0.32 + metal_val * 0.55);
	ALBEDO = col;
	METALLIC = metal_val;
	ROUGHNESS = rough_val;
	SPECULAR = mix(0.48, 0.78, clamp(is_steel + is_gold + is_gem, 0.0, 1.0));

	// Enchanted crystals & runes softly bloom in Forward+!
	vec3 gem_glow = base_col * base_col * is_gem * gem_emission_strength;
	// Very subtle metallic sun-edge glint
	vec3 glint = rim_tint * pow(fresnel, 2.2) * (is_steel * 0.10 + is_gold * 0.16) * smoothstep(0.45, 0.95, luma);
	EMISSION = gem_glow + glint;
}
