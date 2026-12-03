shader_type spatial;
render_mode cull_disabled;
#include "res://art/finishes/surface_gradient.gdshaderinc"

uniform float toast : hint_range(0.0, 1.0);
uniform float char_amount : hint_range(0.0, 1.0);
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 pastry;
varying float side;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 213.9))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), w.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), w.x), w.y);
}

void vertex() {
	pastry = VERTEX.xz * 6.7;
	side = 1.0 - abs(NORMAL.y);
	float a = atan(VERTEX.z, VERTEX.x);
	VERTEX.xz *= 0.98 + 0.042*sin(3.0*a+0.4) + 0.023*cos(7.0*a) + 0.014*sin(13.0*a);
	VERTEX.y += (0.0024*sin(15.0*pastry.x+2.0*cos(6.0*pastry.y)) + 0.0019*cos(12.0*pastry.y))*length(pastry);
}

void fragment() {
	vec2 p = pastry;
	float fine = noise2(p*81.0);
	float medium = noise2(p*11.0);
	float broad = noise2(p*3.0);
	float blisters = smoothstep(0.54, 0.77, medium*0.67 + broad*0.23 + fine*0.10);
	float fold = abs(sin(length(p + vec2(0.16, -0.12))*24.0 + broad*10.0 + medium*1.8));
	float flakes = (1.0-smoothstep(0.07,0.34,fold))*smoothstep(0.25,0.75,broad);
	vec3 pale = mix(vec3(0.69,0.50,0.29), vec3(0.96,0.83,0.60), 0.27+0.65*broad);
	vec3 baked = texture(atlas,clamp(vec2(0.25)+p*0.232,vec2(0.004),vec2(0.496))).rgb;
	vec3 toasted = mix(pale*(0.83+0.13*fine),baked,0.04+0.96*toast);
	toasted *= 1.0 - side*(0.12+0.2*blisters) - flakes*0.09;
	ALBEDO = mix(toasted, vec3(0.12,0.075,0.047)*(0.7+medium), char_amount);
	// Oil catches the raised flakes; the cooked blisters stay drier.
	float lift = medium*0.0006 + blisters*0.00055 - flakes*0.00026;
	NORMAL = height_normal(NORMAL,VERTEX,lift*(1.0-side));
	ROUGHNESS = mix(0.44, 0.68, toast) + 0.09*blisters - 0.075*flakes;
}
