shader_type spatial;
// Old concrete: a real photo, plus rain streaks, damp at the bottom and dark patches

uniform sampler2D concrete_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 0.96, 0.9);

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	// Choose the flat side that this wall faces
	vec3 f = abs(facing);
	vec2 uv = f.y > 0.7 ? place.xz : (f.x > f.z ? place.zy : place.xy);
	vec3 color = texture(concrete_color, uv / 6.0).rgb * tint * 1.7;
	float streaks = texture(patches, vec2(uv.x / 7.0, uv.y / 90.0)).r;   // long and thin
	float spots = texture(patches, uv / 19.0).r;
	color *= mix(0.4, 1.15, smoothstep(0.3, 0.65, streaks));
	color *= mix(0.55, 1.1, smoothstep(0.3, 0.6, spots));
	color *= mix(0.45, 1.0, smoothstep(0.0, 3.5, place.y + spots * 2.0));   // damp near the ground
	ALBEDO = color;
	ROUGHNESS = 0.95;
}
