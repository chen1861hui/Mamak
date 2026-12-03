shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 v_strand_dir;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_strand_dir = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(atlas, UV);
	bool is_hair = UV.x < 0.50;

	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	// Alpha-to-coverage with MSAA preserves feathered hair tips and individual brow hairs without sort glitches.
	ALPHA_SCISSOR_THRESHOLD = is_hair ? 0.20 : 0.11;
	ALPHA_ANTIALIASING_EDGE = is_hair ? 0.36 : 0.42;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0));
	ROUGHNESS = is_hair ? 0.46 : 0.82;
	SPECULAR = is_hair ? 0.42 : 0.12;
}

void light() {
	bool is_hair = UV.x < 0.50;
	vec3 N = NORMAL;
	vec3 L = LIGHT;
	vec3 V = VIEW;
	vec3 H = normalize(L + V);

	// Soft wrapped diffuse prevents dark hair from crushing to flat black in shadow.
	float ndotl = dot(N, L);
	float wrap = is_hair ? 0.30 : 0.15;
	float diff = clamp((ndotl + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += diff * ATTENUATION * LIGHT_COLOR / PI;

	if (is_hair) {
		float lum = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		float jitter = hash12(floor(vec2(UV.x * 520.0, UV.y * 28.0))) - 0.5;
		float strand_shift = (lum - 0.12) * 0.85 + jitter * 0.24;

		// Kajiya-Kay dual-lobe anisotropic hair sheen along strand flow.
		vec3 B = normalize(v_strand_dir);
		vec3 T1 = normalize(B + N * (-0.10 + strand_shift * 0.26));
		vec3 T2 = normalize(B + N * (0.14 + strand_shift * 0.22));
		float dotTH1 = dot(T1, H);
		float sinTH1 = sqrt(max(0.0, 1.0 - dotTH1 * dotTH1));
		float spec1 = pow(sinTH1, 56.0) * 0.24;

		float dotTH2 = dot(T2, H);
		float sinTH2 = sqrt(max(0.0, 1.0 - dotTH2 * dotTH2));
		float spec2 = pow(sinTH2, 20.0) * 0.14;

		float vis = smoothstep(-0.15, 0.25, ndotl);
		vec3 tint_sheen = mix(vec3(0.32, 0.26, 0.22), ALBEDO * 2.2 + vec3(0.08), 0.55);
		vec3 sheen = (vec3(1.0, 0.97, 0.94) * spec1 + tint_sheen * spec2) * vis;
		SPECULAR_LIGHT += sheen * ATTENUATION * LIGHT_COLOR;
	}
}
