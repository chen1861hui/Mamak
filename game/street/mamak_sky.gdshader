shader_type sky;

uniform sampler2D dusk_panorama : source_color, filter_linear, repeat_enable;
uniform sampler2D night_panorama : source_color, filter_linear, repeat_enable;
uniform float night_mix : hint_range(0.0, 1.0) = 0.0;
uniform float afternoon_mix : hint_range(0.0, 1.0) = 0.0;
uniform float sky_yaw = 2.15;
uniform float dusk_exposure = 0.34;
uniform float night_exposure = 0.55;
uniform vec3 dusk_tint : source_color = vec3(0.86, 0.93, 1.04);
uniform vec3 afternoon_tint : source_color = vec3(1.18, 1.12, 1.02);
uniform vec3 night_tint : source_color = vec3(0.75, 0.85, 1.05);

vec2 dir_to_equirect(vec3 d) {
	float phi = atan(d.z, d.x) + sky_yaw;
	float u = fract(phi / (2.0 * PI) + 0.5);
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	return vec2(u, v);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec2 uv = dir_to_equirect(dir);

	vec3 dusk_col = texture(dusk_panorama, uv).rgb * dusk_exposure;
	// Softly lift and warm the dusk HDRI for bright late-afternoon (16:30)
	vec3 day_col = dusk_col * mix(dusk_tint, afternoon_tint * 1.55, afternoon_mix);
	// Subtle golden horizon warmth at twilight
	float horiz = pow(1.0 - abs(dir.y), 4.0);
	day_col += vec3(0.14, 0.09, 0.05) * horiz * (1.0 - night_mix) * (0.4 + 0.6 * afternoon_mix);

	vec3 night_col = texture(night_panorama, uv).rgb * night_exposure * night_tint;
	// Gentle urban Kuala Lumpur horizon glow at night
	night_col += vec3(0.032, 0.038, 0.060) * horiz;

	COLOR = mix(day_col, night_col, night_mix);
}
