shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 tile : source_color = vec4(0.68, 0.73, 0.63, 1);
uniform vec2 size_m = vec2(0.20, 0.15);
varying vec3 world;
varying vec3 face;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec2 p = abs(face.y) > 0.7 ? world.xz : (abs(face.z) > 0.7 ? world.xy : world.zy);
	vec2 grid = p / size_m;
	vec2 edge = (0.5 - abs(fract(grid) - 0.5)) * size_m;
	float dist = min(edge.x, edge.y);
	float aa = max(fwidth(dist),0.0004);
	float glaze = smoothstep(0.001-aa,0.0026+aa,dist);
	vec3 patina = texture(grain,p*1.35).rgb;
	float tile_tone = fract(sin(dot(floor(grid),vec2(17.3,40.9)))*4375.8);
	ALBEDO = mix(tile.rgb*0.54, tile.rgb*(0.89+0.11*tile_tone+0.09*patina.r),glaze);
	ROUGHNESS = mix(0.86,0.31+0.12*patina.g,glaze);
}
