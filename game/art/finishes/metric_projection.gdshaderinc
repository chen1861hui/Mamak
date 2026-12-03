// Tangent and texture-V axes for a metre-aligned projection on the dominant face.
// A right-handed tangent frame uses -V because image rows run downwards.
void surface_axes(vec3 face, out vec3 u, out vec3 v) {
	vec3 n = abs(face);
	if (n.y >= max(n.x, n.z)) {
		u = vec3(1, 0, 0);
		v = vec3(0, 0, sign(face.y));
	} else if (n.z >= n.x) {
		u = vec3(sign(face.z), 0, 0);
		v = vec3(0, -1, 0);
	} else {
		u = vec3(0, 0, -sign(face.x));
		v = vec3(0, -1, 0);
	}
}

vec3 relief_normal(vec3 n, vec3 u, vec3 v, vec2 rg, float depth) {
	vec2 slope = (rg * 2.0 - 1.0) * depth;
	vec3 bump = u * slope.x - v * slope.y;
	return normalize(n + bump - n * dot(bump, n));
}
