shader_type spatial;
#include "res://art/finishes/metric_projection.gdshaderinc"

uniform sampler2D color_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Linear RGB stores OpenGL normal X/Y and the matching scan's roughness.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear_plan : repeat_disable, filter_linear_mipmap;
uniform int finish : hint_enum("Floor","Five-foot way","Dado","Plaster","Ceiling");
uniform float repeat_m = 2.0;
uniform float relief_depth = 0.45;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 u, v;
	surface_axes(face, u, v);
	if (finish == 2) {
		// Straighten the diagonal joints in the original ceramic scan.
		vec3 a = (u + v) * 0.707107;
		v = (v - u) * 0.707107;
		u = a;
	}
	vec2 uv = vec2(dot(world,u),dot(world,v)) / repeat_m;
	vec3 base = texture(color_map,uv).rgb;
	vec3 detail = texture(relief,uv).rgb;
	float rough = detail.b;
	float ao = 1.0;
	if (finish <= 1) {
		vec3 wear = texture(wear_plan,(world.xz + vec2(6.15,3.3)) / vec2(14.5,12.0)).rgb;
		rough = clamp((finish == 0 ? 0.17 : 0.23) + rough * 0.81 - wear.r * 0.10 - wear.b * 0.18, 0.19, 0.9);
		ao -= 0.48 * wear.g;
		base *= 1.0 - 0.14 * wear.g - 0.09 * wear.b;
		// Two inlaid bands run around the shophouse, crossing both open thresholds.
		float border = min(6.0 - abs(world.x), min(world.z+3.12,6.48-world.z));
		float aa = max(fwidth(border),0.0008);
		float band = 1.0 - smoothstep(0.028-aa,0.028+aa,abs(border-0.18));
		float rule = 1.0 - smoothstep(0.007-aa,0.007+aa,abs(border-0.24));
		base *= mix(vec3(1),vec3(0.27,0.47,0.38),max(band,rule));
	} else if (finish == 2) {
		float joint = smoothstep(0.70,0.88,rough);
		rough = 0.23 + 0.20 * rough + joint * 0.35;
		// A splash zone on the tiles behind the tap and a worn lower course.
		float splash = exp(-dot((world.xy-vec2(3.87,1.04))*vec2(2.4,4.2),
			(world.xy-vec2(3.87,1.04))*vec2(2.4,4.2))) * step(world.z,-2.95);
		rough -= 0.14 * splash;
		base *= 1.0 - 0.07*splash - 0.13*(1.0-smoothstep(0.09,0.33,world.y));
	} else if (finish == 4) {
		vec2 panel = fract((world.xz+vec2(0.14,0.27))/vec2(1.22,2.44));
		vec2 edge = min(panel,1.0-panel)*vec2(1.22,2.44);
		float gap = min(edge.x,edge.y);
		float aa = max(fwidth(gap),0.0004);
		float seam = 1.0-smoothstep(0.0015-aa,0.003+aa,gap);
		base = mix(vec3(0.80,0.78,0.70),base,0.32)*(1.0-0.30*seam);
		rough = 0.82;
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = relief_normal(NORMAL,mat3(VIEW_MATRIX)*u,mat3(VIEW_MATRIX)*v,detail.rg,relief_depth);
}
