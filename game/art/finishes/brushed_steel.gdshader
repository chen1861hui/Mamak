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
	float rough = surface_roughness + (detail.b - 0.46) * 0.92;
	// Cook-side wipe around the iron. Restrict it to the horizontal steel worktop.
	float ring_distance = length((world.xz - vec2(0.0,-0.06)) * vec2(1.0,1.02));
	float halo = (1.0-smoothstep(0.008,0.102,abs(ring_distance-0.48))) * (1.0-smoothstep(0.002,0.018,abs(world.y-0.946)));
	base *= mix(vec3(1),vec3(0.87,0.80,0.69),halo*(0.5+detail.b));
	ALBEDO = base;
	METALLIC = metallicity;
	ROUGHNESS = clamp(rough - halo * 0.068,0.15,0.64);
	// Keep cylindrical silhouettes smooth while the brushed relief crosses them.
	NORMAL = relief_normal(NORMAL,normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*u),
		normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*v),detail.rg,0.28);
}
