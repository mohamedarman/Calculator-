shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.14;
uniform float wind_speed = 1.65;
uniform float wetness = 0.0;
uniform vec4 tip_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying float v_height_t;

void vertex() {
	v_height_t = clamp(VERTEX.y * 1.4, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(wp.x * 0.38 + TIME * wind_speed) * cos(wp.z * 0.32 + TIME * wind_speed * 0.82);
	float flutter = sin(wp.x * 1.7 + wp.z * 1.3 + TIME * wind_speed * 2.1) * 0.35;
	float bend = (gust + flutter) * wind_strength * (v_height_t * v_height_t);
	VERTEX.x += bend;
	VERTEX.z += bend * 0.55;
}

void fragment() {
	vec3 base = COLOR.rgb * mix(vec3(0.52, 0.58, 0.42), tip_tint.rgb, v_height_t);
	base *= mix(1.0, 0.78, wetness);
	ALBEDO = base;
	ROUGHNESS = mix(0.84, 0.42, wetness);
	METALLIC = 0.0;
	SPECULAR = mix(0.18, 0.45, wetness);
	AO = mix(0.45, 1.0, v_height_t);
}
