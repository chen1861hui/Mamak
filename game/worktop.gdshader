shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 quadrant;
uniform float scale_m = 0.65;
uniform float metallicity = 0.6;
uniform float surface_roughness = 0.36;
varying vec3 local_pos;
varying vec3 local_normal;
void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}
void fragment() {
	vec3 n = abs(normalize(local_normal));
	vec2 projected = n.y > max(n.x,n.z) ? local_pos.xz : (n.x > n.z ? local_pos.zy : local_pos.xy);
	vec2 uv = 1.0 - abs(mod(projected / scale_m + vec2(0.61,0.42), 2.0) - 1.0);
	vec3 sample_color = texture(atlas, quadrant + 0.004 + uv * 0.492).rgb;
	ALBEDO = sample_color;
	METALLIC = metallicity;
	ROUGHNESS = clamp(surface_roughness + 0.13 * (0.5 - dot(sample_color,vec3(0.333))),0.1,0.9);
}
