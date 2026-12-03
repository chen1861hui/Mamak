shader_type spatial;
#include "res://art/finishes/metric_projection.gdshaderinc"

uniform sampler2D steel_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D steel_nr : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float metallicity = 0.72;
uniform float surface_roughness = 0.31;
uniform float repeat_m = 0.68;
varying vec3 metres;
varying vec3 face;
varying vec3 world;

void vertex() {
	metres = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	face = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 u, v;
	surface_axes(face,u,v);
	vec2 uv = vec2(dot(metres,u),dot(metres,v)) / repeat_m;
	vec3 base = texture(steel_color,uv).rgb;
	vec3 detail = texture(steel_nr,uv).rgb;
	// Large-scale cross-grain wipe variation breaks up tiling across 2m benches and table tops.
	vec2 macro_uv = vec2(dot(world, u) * 0.27 + 0.13, dot(world, v) * 0.21 + 0.37);
	float macro_smudge = texture(steel_nr, macro_uv).b - 0.5;
	float rough = surface_roughness + (detail.b - 0.46) * 0.92 + macro_smudge * 0.14;
	float top_band = 1.0 - smoothstep(0.004, 0.025, abs(world.y - 1.0));
	// Cook-side oil wipe halo around the cast-iron griddle on the horizontal steel worktop.
	float ring_distance = length((world.xz - vec2(0.0,-0.06)) * vec2(1.0,1.02));
	float halo = (1.0-smoothstep(0.008,0.105,abs(ring_distance-0.48))) * (1.0-smoothstep(0.002,0.018,abs(world.y-0.946)));
	base *= mix(vec3(1.0),vec3(0.86,0.79,0.68),halo*(0.5+detail.b));
	// Subtle flour-and-oil kneading sheen in the centre of the prep worktop (+X side).
	float prep_patch = exp(-dot((world.xz - vec2(2.05, 0.04)) * vec2(2.1, 2.8),
		(world.xz - vec2(2.05, 0.04)) * vec2(2.1, 2.8))) * top_band;
	base = mix(base, base * vec3(1.03, 1.02, 0.97), prep_patch * 0.22);
	rough += prep_patch * (0.09 - 0.14 * smoothstep(0.45, 0.72, detail.b));
	// Subtle circular scuff ring beneath the enamel plate stack (-X bench).
	float stack_r = length(world.xz - vec2(-2.55, 0.24));
	float stack_ring = (1.0 - smoothstep(0.01, 0.06, abs(stack_r - 0.17))) * top_band;
	rough += stack_ring * 0.09;
	base *= 1.0 - stack_ring * 0.04;
	// Rolled vertical lips and cabinet corners catch slightly crisper highlights.
	float edge_sheen = (1.0 - abs(normalize(face).y)) * 0.04;
	ALBEDO = base * vec3(0.88, 0.89, 0.90) * (1.0 - macro_smudge * 0.08);
	METALLIC = metallicity;
	ROUGHNESS = clamp(rough - halo * 0.075 - edge_sheen, 0.14, 0.66);
	// Keep cylindrical silhouettes smooth while the brushed relief crosses them.
	NORMAL = relief_normal(NORMAL,normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*u),
		normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*v),detail.rg,0.38);
}
