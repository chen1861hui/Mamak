// Height in metres. A screen-space surface gradient works on meshes without UVs.
vec3 height_normal(vec3 n, vec3 position, float height) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 x_axis = cross(dy,n);
	vec3 y_axis = cross(n,dx);
	float area = dot(dx,x_axis);
	vec3 slope = x_axis*dFdx(height) + y_axis*dFdy(height);
	return normalize(n - slope*sign(area)/max(abs(area),0.00000001));
}
