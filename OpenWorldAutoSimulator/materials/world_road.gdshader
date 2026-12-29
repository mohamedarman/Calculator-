shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.58, 0.58, 0.60, 1.0);
uniform float uv_scale_near = 0.22;
uniform float uv_scale_far = 0.055;
uniform float normal_strength = 0.85;
uniform float wetness = 0.0; // 0 = dry, 1 = rainy wet asphalt with glossy puddles

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Dual-scale rotated world-space sampling prevents visible tiling repetition
	vec2 wp = v_world_pos.xz;
	vec2 uv_a = wp * uv_scale_near;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	vec2 uv_b = (rot * wp) * uv_scale_far;

	float macro = vnoise(wp * 0.045) * 0.65 + vnoise(wp * 0.14) * 0.35;
	float grime = vnoise(wp * 0.28 + vec2(11.3, 4.7));

	vec3 col_a = texture(albedo_tex, uv_a).rgb;
	vec3 col_b = texture(albedo_tex, uv_b).rgb;
	vec3 base_col = mix(col_a, col_b, 0.36) * tint.rgb;

	// Subtle macro patching and dusty wear toward variation zones
	base_col *= mix(0.82, 1.12, macro);
	base_col = mix(base_col, base_col * vec3(1.08, 1.02, 0.90), smoothstep(0.62, 0.92, grime) * 0.24 * (1.0 - wetness));

	// Rain puddles (world-space smooth patches that darken tarmac and become mirror-smooth)
	float puddle_mask = smoothstep(0.46, 0.68, vnoise(wp * 0.12 + vec2(3.1, 7.9))) * wetness;
	base_col *= mix(1.0, 0.56, wetness * 0.65 + puddle_mask * 0.35);

	// Dual normal blend flattened smoothly inside wet puddles
	vec3 n_a = texture(normal_tex, uv_a).rgb;
	vec3 n_b = texture(normal_tex, uv_b).rgb;
	vec3 n_mix = mix(n_a, n_b, 0.32);
	NORMAL_MAP = n_mix;
	NORMAL_MAP_DEPTH = normal_strength * mix(1.0, 0.14, puddle_mask);

	float r_tex = mix(texture(rough_tex, uv_a).r, texture(rough_tex, uv_b).r, 0.35);
	float dry_rough = clamp(r_tex * 0.88 + 0.14, 0.42, 0.94);
	float wet_rough = mix(0.28, 0.05, puddle_mask);

	ALBEDO = base_col;
	ROUGHNESS = mix(dry_rough, wet_rough, wetness);
	METALLIC = mix(0.04, 0.18, puddle_mask);
	SPECULAR = mix(0.38, 0.88, max(wetness * 0.65, puddle_mask));
}
