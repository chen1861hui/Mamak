shader_type spatial;
#include "res://art/finishes/surface_gradient.gdshaderinc"
uniform float formed : hint_range(0.0, 1.0);
uniform float fold : hint_range(0.0, 1.0);
varying float crease;
varying vec3 skin;

void vertex() {
	vec3 p = VERTEX;
	skin = p;
	float roughness = 1.0 - formed;
	float lump = sin(p.x*19.0+p.z*6.0)*cos(p.y*12.0-p.z*14.0);
	crease = exp(-55.0*abs(p.z + 0.14*sin(7.0*p.x) - 0.025));
	VERTEX += NORMAL * (0.038*roughness*lump - 0.03*crease*(0.2+roughness));
	VERTEX.y += fold*0.17*smoothstep(-0.04,0.42,p.z);
	VERTEX.y = max(-0.42,VERTEX.y);
}

void fragment() {
	float grain = sin(107.0*skin.x+49.0*skin.z) * sin(66.0*skin.y-93.0*skin.z);
	float fold_line = sin(26.0*skin.x+9.0*skin.y+1.8*sin(18.0*skin.z));
	float flour = smoothstep(0.20,0.79,0.35*grain+0.42*fold_line+0.38*crease)*(1.0-0.72*formed);
	vec3 dough = mix(vec3(0.77,0.63,0.43),vec3(0.90,0.78,0.54),formed);
	ALBEDO = mix(dough,vec3(0.84,0.76,0.61),0.34*flour)*(1.0-0.11*crease);
	NORMAL = height_normal(NORMAL,VERTEX,0.00009*grain + 0.00022*fold_line*(1.0-formed));
	ROUGHNESS = mix(0.78,0.43,formed) + 0.09*flour;
}
