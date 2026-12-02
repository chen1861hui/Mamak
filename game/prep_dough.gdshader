shader_type spatial;
uniform float formed : hint_range(0.0, 1.0);
uniform float fold : hint_range(0.0, 1.0);
varying float crease;

void vertex() {
	vec3 p = VERTEX;
	float roughness = 1.0 - formed;
	float lump = sin(p.x*19.0+p.z*6.0)*cos(p.y*12.0-p.z*14.0);
	crease = exp(-55.0*abs(p.z + 0.14*sin(7.0*p.x) - 0.025));
	VERTEX += NORMAL * (0.038*roughness*lump - 0.03*crease*(0.2+roughness));
	VERTEX.y += fold*0.17*smoothstep(-0.04,0.42,p.z);
	VERTEX.y = max(-0.42,VERTEX.y);
}

void fragment() {
	ALBEDO = mix(vec3(0.77,0.63,0.43),vec3(0.9,0.78,0.54),formed) * (1.0-0.11*crease);
	ROUGHNESS = mix(0.85,0.48,formed);
}
