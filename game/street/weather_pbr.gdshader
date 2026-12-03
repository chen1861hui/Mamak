shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint : source_color = vec4(1.0);
uniform float albedo_strength : hint_range(0.0, 1.0) = 1.0;
uniform float uv_scale = 0.28;
uniform float normal_strength = 0.85;
uniform float roughness_scale = 0.90;
uniform float metallic_val = 0.0;

uniform float macro_variation = 0.14;
uniform float ground_grime_strength = 0.22;
uniform float ground_grime_height = 0.48;
uniform float rain_streak_strength = 0.0;
uniform float drip_top_y = 6.90;

varying vec3 w_pos;
varying vec3 w_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(w_nrm);
	vec3 blend = pow(an, vec3(6.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec2 uv_x = w_pos.zy * uv_scale;
	vec2 uv_y = w_pos.xz * uv_scale;
	vec2 uv_z = w_pos.xy * uv_scale;

	vec3 alb = texture(albedo_tex, uv_x).rgb * blend.x
		+ texture(albedo_tex, uv_y).rgb * blend.y
		+ texture(albedo_tex, uv_z).rgb * blend.z;
	float rgh = texture(rough_tex, uv_x).r * blend.x
		+ texture(rough_tex, uv_y).r * blend.y
		+ texture(rough_tex, uv_z).r * blend.z;
	vec3 nrm = texture(normal_tex, uv_x).rgb * blend.x
		+ texture(normal_tex, uv_y).rgb * blend.y
		+ texture(normal_tex, uv_z).rgb * blend.z;

	// World-space macro patch variation so large surfaces never look flat
	float m1 = vnoise(w_pos.xz * 0.22 + w_pos.y * 0.17);
	float m2 = vnoise(w_pos.xz * 0.65 - w_pos.y * 0.35);
	float macro = (m1 * 0.65 + m2 * 0.35) - 0.5;
	float shade = 1.0 + macro * macro_variation * 2.0;

	// Subtle ground-splash grime along column bases, lower walls & kerbs
	float grime = (1.0 - smoothstep(0.0, ground_grime_height, w_pos.y)) * (1.0 - an.y);
	grime *= (0.65 + 0.55 * m2) * ground_grime_strength;
	shade *= (1.0 - grime);

	// Optional tropical rainwater streaking cascading down from parapet/ledges
	float streak = 0.0;
	if (rain_streak_strength > 0.001) {
		float horiz_coord = (an.x > an.z) ? w_pos.z : w_pos.x;
		float s_col = vnoise(vec2(horiz_coord * 2.4, 3.7)) * 0.65 + vnoise(vec2(horiz_coord * 6.8, 9.1)) * 0.35;
		float below_top = smoothstep(drip_top_y - 2.6, drip_top_y, w_pos.y);
		streak = smoothstep(0.42, 0.85, s_col) * below_top * (1.0 - an.y) * rain_streak_strength;
		shade *= (1.0 - streak);
	}

	// For full-albedo ground materials (asphalt/tiles, albedo_strength >= 0.99), use full RGB albedo.
	// For painted architectural walls (albedo_strength < 0.99), normalize texture luma against its
	// low-mip average so plaster/concrete adds only neutral light albedo variation (zero darkening
	// or tan/brown hue shift) while retaining full normal & roughness surface grime.
	vec3 base_alb;
	if (albedo_strength >= 0.99) {
		base_alb = alb;
	} else {
		vec3 alb_avg = textureLod(albedo_tex, uv_x, 6.0).rgb * blend.x
			+ textureLod(albedo_tex, uv_y, 6.0).rgb * blend.y
			+ textureLod(albedo_tex, uv_z, 6.0).rgb * blend.z;
		const vec3 LUMA = vec3(0.299, 0.587, 0.114);
		float detail = (dot(alb, LUMA) / max(dot(alb_avg, LUMA), 0.05)) - 1.0;
		float light_var = clamp(1.0 + detail * albedo_strength * 0.45, 0.86, 1.12);
		base_alb = vec3(light_var);
	}

	ALBEDO = base_alb * tint.rgb * shade;
	ROUGHNESS = clamp(rgh * roughness_scale + grime * 0.35 + streak * 0.45 - macro * 0.08, 0.18, 0.98);
	METALLIC = metallic_val;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
}
