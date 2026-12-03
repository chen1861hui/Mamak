shader_type spatial;
#include "res://art/finishes/surface_gradient.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 quadrant;
uniform float scale_m = 0.65;
uniform float metallicity = 0.6;
uniform float surface_roughness = 0.36;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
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
	vec3 wear = texture(grain,projected * vec2(1.8,2.0)).rgb;
	float roughness = surface_roughness + 0.17 * (wear.b - 0.5);
	if (quadrant.x > 0.25 && quadrant.y < 0.25) {
		// The central cooking patch retains oil; the outer lip is drier.
		float rim = smoothstep(0.35, 0.46, length(local_pos.xz));
		float film = (1.0-rim) * (0.52+0.38*wear.r);
		sample_color *= mix(vec3(0.85,0.85,0.84),vec3(1.28,1.06,0.85),rim);
		roughness += 0.13*rim - 0.13*film;
		float patina = dot(sample_color,vec3(0.30,0.59,0.11));
		NORMAL = height_normal(NORMAL,VERTEX,patina*0.0009 + wear.g*0.00014);
	}
	ALBEDO = sample_color;
	METALLIC = metallicity;
	ROUGHNESS = clamp(roughness + 0.13 * (0.5 - dot(sample_color,vec3(0.333))),0.1,0.9);
}
