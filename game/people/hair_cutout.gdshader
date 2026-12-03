shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 v_strand_dir;
varying vec3 v_up_dir;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_strand_dir = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	v_up_dir = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(atlas, UV);
	bool is_hair = UV.x < 0.50;

	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	// Alpha-to-coverage with MSAA preserves feathered hair tips and individual brow hairs without sort glitches.
	ALPHA_SCISSOR_THRESHOLD = is_hair ? 0.20 : 0.18;
	ALPHA_ANTIALIASING_EDGE = is_hair ? 0.36 : 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0));
	ROUGHNESS = is_hair ? 0.58 : 0.86;
	SPECULAR = is_hair ? 0.24 : 0.08;
}

void light() {
	bool is_hair = UV.x < 0.50;
	vec3 N = NORMAL;
	vec3 L = LIGHT;
	vec3 V = VIEW;
	vec3 H = normalize(L + V);

	// Soft wrapped diffuse prevents dark hair from crushing to flat black in shadow.
	float ndotl = dot(N, L);
	float wrap = is_hair ? 0.26 : 0.22;
	float diff = clamp((ndotl + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += diff * ATTENUATION * LIGHT_COLOR / PI;

	if (is_hair) {
		float lum = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		float jitter = hash12(floor(vec2(UV.x * 520.0, UV.y * 28.0))) - 0.5;
		float strand_shift = clamp((lum - 0.12) * 0.60 + jitter * 0.18, -0.35, 0.35);

		// Project strand flow onto tangent plane and align sign consistently with head-up across UV seams.
		vec3 up_proj = v_up_dir - N * dot(v_up_dir, N);
		vec3 up_fallback = length(up_proj) > 0.001 ? normalize(up_proj) : vec3(0.0, 1.0, 0.0);
		vec3 b_proj = v_strand_dir - N * dot(v_strand_dir, N);
		vec3 B = length(b_proj) > 0.001 ? normalize(b_proj) : up_fallback;
		if (dot(B, up_fallback) < 0.0) {
			B = -B;
		}

		// Energy-conserving dual-lobe Kajiya-Kay specular tinted by hair colour (never white glare on dark hair).
		vec3 T1 = normalize(B + N * (-0.08 + strand_shift * 0.16));
		vec3 T2 = normalize(B + N * (0.12 + strand_shift * 0.14));
		float dotTH1 = dot(T1, H);
		float sinTH1 = sqrt(max(0.0, 1.0 - dotTH1 * dotTH1));
		float spec1 = pow(sinTH1, 76.0) * 0.036;

		float dotTH2 = dot(T2, H);
		float sinTH2 = sqrt(max(0.0, 1.0 - dotTH2 * dotTH2));
		float spec2 = pow(sinTH2, 26.0) * 0.018;

		float ndotv = max(dot(N, V), 0.0);
		float vis = smoothstep(0.0, 0.35, ndotl) * smoothstep(0.0, 0.25, ndotv);
		vec3 hair_col = max(ALBEDO, vec3(0.035));
		vec3 primary_tint = mix(hair_col * 2.2 + vec3(0.10, 0.09, 0.08), vec3(0.55, 0.52, 0.49), 0.35);
		vec3 secondary_tint = hair_col * 1.6 + vec3(0.04, 0.03, 0.025);
		vec3 sheen = (primary_tint * spec1 + secondary_tint * spec2) * vis;

		vec3 light_spec = sheen * ATTENUATION * LIGHT_COLOR / PI;
		vec3 max_spec = vec3(0.048) + ALBEDO * 0.16;
		SPECULAR_LIGHT += min(light_spec, max_spec);
	}
}
