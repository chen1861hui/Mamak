shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shirt_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 shirt_tint : source_color = vec4(1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;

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

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	float mask = texture(shirt_mask, UV).r * tint_amount;
	float shade = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 tinted = shirt_tint.rgb * clamp(shade * 1.55 + 0.45, 0.0, 1.55);
	vec3 albedo = mix(base, tinted, mask);

	// Canonical opaque atlas regions (Godot UV v=0 top, v=1 bottom):
	// Skin:  u in [0.00, 0.50], v in [0.50, 1.00]
	// Eyes:  u in [0.50, 0.75], v in [0.75, 1.00]
	// Shoes: u in [0.75, 1.00], v in [0.50, 0.75]
	bool is_skin = UV.x < 0.50 && UV.y > 0.50;
	bool is_eye = UV.x >= 0.50 && UV.x < 0.75 && UV.y > 0.75;
	bool is_shoes = UV.x >= 0.75 && UV.y > 0.50 && UV.y <= 0.75;

	float view_dist = length(VERTEX);
	float near_fade = clamp(1.0 - smoothstep(1.2, 4.5, view_dist), 0.0, 1.0);

	if (is_eye) {
		// Wet corneal specular and clearcoat catchlights.
		ALBEDO = albedo;
		ROUGHNESS = 0.06;
		SPECULAR = 1.0;
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.03;
	} else if (is_skin) {
		// Skin local coordinates matching MakeHuman UV (su left->right, sv bottom->top).
		vec2 suv = vec2(UV.x * 2.0, (1.0 - UV.y) * 2.0);
		float n_fine = vnoise(suv * 340.0);
		float n_med = vnoise(suv * 115.0 + vec2(17.3, 9.1));
		float pore = (n_fine * 0.62 + n_med * 0.38) - 0.5;

		// Soft natural matte-satin skin: restrained T-zone and lip variation to avoid oily gloss under fluorescent tubes.
		float lip_zone = exp(-pow((suv.x - 0.908) / 0.015, 2.0) - pow((suv.y - 0.500) / 0.026, 2.0));
		float t_zone = exp(-pow((suv.x - 0.855) / 0.048, 2.0) - pow((suv.y - 0.500) / 0.036, 2.0));
		float skin_rough = clamp(0.71 - 0.045 * t_zone - 0.11 * lip_zone + pore * 0.06, 0.56, 0.78);

		// Subtle tangent-space pore micro-normal up close to remove waxy doll smoothness.
		if (near_fade > 0.01) {
			float eps = 0.0008;
			float nx = vnoise((suv + vec2(eps, 0.0)) * 340.0) - n_fine;
			float ny = vnoise((suv + vec2(0.0, eps)) * 340.0) - n_fine;
			float bump = 0.14 * near_fade * (1.0 - 0.5 * lip_zone);
			NORMAL = normalize(NORMAL + TANGENT * (-nx * bump) + BINORMAL * (-ny * bump));
		}

		// Subtle skin peach-fuzz grazing lift.
		float ndotv = max(dot(NORMAL, VIEW), 0.0);
		float fuzz = pow(1.0 - ndotv, 4.0) * 0.035;
		ALBEDO = clamp(albedo + albedo * fuzz, vec3(0.0), vec3(1.0));
		ROUGHNESS = skin_rough;
		SPECULAR = 0.26 + 0.05 * lip_zone;
		SSS_STRENGTH = 0.38;
		BACKLIGHT = albedo * vec3(0.28, 0.095, 0.05);
	} else if (is_shoes) {
		ALBEDO = albedo;
		ROUGHNESS = 0.48;
		SPECULAR = 0.42;
	} else {
		// Cotton, denim and slacks: matte woven cloth with subtle micro-weave.
		float weave = vnoise(UV * 680.0) - 0.5;
		ALBEDO = albedo;
		ROUGHNESS = clamp(0.87 + weave * 0.06, 0.80, 0.95);
		SPECULAR = 0.20;
	}
}
