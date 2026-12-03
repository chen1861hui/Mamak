shader_type spatial;
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shirt_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 shirt_tint : source_color = vec4(1.0);

void fragment() {
	vec3 cloth = texture(atlas, UV).rgb;
	float mask = texture(shirt_mask, UV).r;
	// Preserve the baked folds and seams while changing the fabric colour.
	float shade = dot(cloth, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(cloth, shirt_tint.rgb * clamp(shade * 1.6 + 0.5, 0.0, 1.6), mask);
	ROUGHNESS = 0.64;
	SPECULAR = 0.7;
}
