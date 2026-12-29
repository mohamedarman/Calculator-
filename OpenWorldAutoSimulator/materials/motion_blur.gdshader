shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 blur_dir = vec2(0.0, 0.0); // Camera turn velocity vector
uniform float radial_strength = 0.0;   // Forward speed radial blur (0 = crisp clear)
uniform float vignette_strength = 0.14;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center_vec = uv - vec2(0.5, 0.5);
	vec2 vel = blur_dir + center_vec * radial_strength;
	float speed = length(vel);

	vec3 col = texture(screen_tex, uv).rgb;
	if (speed > 0.0006) {
		vec2 step_uv = clamp(vel, vec2(-0.022), vec2(0.022)) / 6.0;
		vec3 acc = col * 0.24;
		float wsum = 0.24;
		for (int i = 1; i <= 5; i++) {
			float fi = float(i);
			float w = mix(0.14, 0.05, fi / 5.0);
			acc += texture(screen_tex, clamp(uv + step_uv * fi, vec2(0.001), vec2(0.999))).rgb * w;
			acc += texture(screen_tex, clamp(uv - step_uv * fi, vec2(0.001), vec2(0.999))).rgb * w;
			wsum += 2.0 * w;
		}
		col = acc / wsum;
	}

	// Subtle cinematic vignette (very gentle so HUD & edges stay clear)
	float dist = length(center_vec * vec2(1.15, 0.95));
	float vig = 1.0 - smoothstep(0.45, 0.98, dist) * vignette_strength;
	col *= vig;

	COLOR = vec4(col, 1.0);
}
