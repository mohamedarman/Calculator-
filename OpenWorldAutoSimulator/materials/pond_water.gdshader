shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.08, 0.28, 0.34, 0.88);
uniform vec4 deep_color : source_color = vec4(0.02, 0.12, 0.22, 0.95);
uniform vec4 sky_horizon_color : source_color = vec4(0.82, 0.68, 0.56, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform vec3 sun_dir = vec3(-0.62, 0.28, -0.73);
uniform float wave_speed = 0.055;
uniform float wave_scale = 0.34;
uniform float ripple_strength = 0.14;
uniform float rain_intensity = 0.0;

// Real-time planar reflection SubViewport texture (updated from camera mirrored across water plane)
uniform sampler2D planar_reflection_tex : filter_linear, repeat_disable;
uniform float planar_reflection_strength = 0.0;
uniform float reflection_distortion = 0.008;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

float rain_ripple(vec2 wp, float t) {
	vec2 cell = floor(wp * 0.9);
	vec2 local = fract(wp * 0.9) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(t * 0.85 + rnd);
	float dist = length(local - (vec2(rnd, fract(rnd * 7.3)) - 0.5) * 0.35);
	float ring = sin((dist - phase * 0.45) * 42.0) * exp(-abs(dist - phase * 0.45) * 18.0);
	return ring * (1.0 - phase) * rain_intensity;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	float swell = sin(wp.x * 0.45 + TIME * 1.15) * cos(wp.z * 0.40 - TIME * 0.92) * 0.025;
	VERTEX.y += swell;
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * wave_scale + vec2(TIME * wave_speed, TIME * wave_speed * 0.65);
	vec2 uv2 = v_world_pos.xz * (wave_scale * 1.65) + vec2(-TIME * wave_speed * 0.72, TIME * wave_speed * 0.48);

	float h0 = fbm(uv1) * 0.6 + fbm(uv2) * 0.4;
	float hx = fbm(uv1 + vec2(0.18, 0.0)) * 0.6 + fbm(uv2 + vec2(0.18, 0.0)) * 0.4;
	float hz = fbm(uv1 + vec2(0.0, 0.18)) * 0.6 + fbm(uv2 + vec2(0.0, 0.18)) * 0.4;

	float r_rip = rain_ripple(v_world_pos.xz, TIME);
	vec3 n_ws = normalize(vec3(
		(h0 - hx) * ripple_strength * 6.0 + r_rip * 0.38,
		1.0,
		(h0 - hz) * ripple_strength * 6.0 + r_rip * 0.38
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);

	vec3 v_ws = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(n_ws, v_ws), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.24, 0.85, h0));
	vec3 sky_fallback = mix(sky_horizon_color.rgb * 0.55, sun_color.rgb, clamp(dot(reflect(-v_ws, n_ws), normalize(sun_dir)) * 0.5 + 0.5, 0.0, 1.0) * 0.65);

	vec3 refl_col = sky_fallback;
	if (planar_reflection_strength > 0.01) {
		vec2 refl_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + n_ws.xz * reflection_distortion;
		refl_uv = clamp(refl_uv, vec2(0.002), vec2(0.998));
		vec3 planar = texture(planar_reflection_tex, refl_uv).rgb;
		refl_col = mix(sky_fallback, planar, clamp(planar_reflection_strength, 0.0, 1.0));
	}

	float refl_mix = clamp(fresnel * 0.80 + 0.20 * planar_reflection_strength, 0.0, 0.90);
	vec3 col = mix(water_col, refl_col, refl_mix * 0.45);

	// Crisp sun / moon sparkle
	vec3 refl_sun = reflect(-normalize(sun_dir), n_ws);
	float spec = pow(max(dot(refl_sun, v_ws), 0.0), 120.0);
	col += sun_color.rgb * spec * mix(0.62, 0.18, rain_intensity);

	// Subtle rain-drop ring shimmer
	col += vec3(0.75, 0.82, 0.88) * max(r_rip, 0.0) * 0.22;

	// Edge bank foam highlight
	float edge_x = min(abs(UV.x), abs(1.0 - UV.x));
	float edge_y = min(abs(UV.y), abs(1.0 - UV.y));
	float edge_dist = min(edge_x, edge_y);
	float foam = (1.0 - smoothstep(0.0, 0.035, edge_dist)) * (0.28 + 0.22 * vnoise(v_world_pos.xz * 1.4 + TIME * 0.35));
	col = mix(col, vec3(0.84, 0.88, 0.90), foam * 0.45);

	ALBEDO = col;
	EMISSION = refl_col * refl_mix * 0.58 * (1.0 - foam * 0.7);
	ROUGHNESS = mix(0.05, 0.18, h0) + rain_intensity * 0.12;
	METALLIC = 0.06;
	SPECULAR = 0.78;
	ALPHA = mix(shallow_color.a, deep_color.a, fresnel * 0.45 + 0.45);
}
