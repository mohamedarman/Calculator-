shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.08, 0.28, 0.34, 0.86);
uniform vec4 deep_color : source_color = vec4(0.03, 0.14, 0.24, 0.94);
uniform vec4 sun_color : source_color = vec4(1.0, 0.76, 0.44, 1.0);
uniform vec3 sun_dir = vec3(-0.62, 0.28, -0.73);
uniform float wave_speed = 0.045;
uniform float wave_scale = 0.32;
uniform float ripple_strength = 0.22;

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

	vec3 n_ws = normalize(vec3((h0 - hx) * ripple_strength * 6.0, 1.0, (h0 - hz) * ripple_strength * 6.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);

	vec3 v_ws = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(dot(n_ws, v_ws), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);

	vec3 sky_tint = mix(vec3(0.32, 0.46, 0.56), vec3(0.95, 0.72, 0.48), clamp(dot(reflect(-v_ws, n_ws), normalize(sun_dir)) * 0.5 + 0.5, 0.0, 1.0));
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.25, 0.85, h0));
	vec3 col = mix(water_col, sky_tint, fresnel * 0.68);

	// Golden-hour sun sparkle
	vec3 refl = reflect(-normalize(sun_dir), n_ws);
	float spec = pow(max(dot(refl, v_ws), 0.0), 110.0);
	col += sun_color.rgb * spec * 0.48;

	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.24, h0);
	METALLIC = 0.06;
	SPECULAR = 0.65;
	ALPHA = mix(shallow_color.a, deep_color.a, fresnel * 0.5 + 0.45);
}
