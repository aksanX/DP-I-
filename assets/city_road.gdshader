shader_type spatial;
// City streets: Procheta's road (road.gdshader), the same look on every street.
// One change: her lines are placed by world position, which only works on a road going
// north-south. Here they follow the street itself, so east-west streets look the same too.
// Crossings use markings = false: the same asphalt without lines.

uniform sampler2D asphalt_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_rough : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;   // soft noise
uniform float lane_width = 4.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.7;
uniform bool follow_uv = false;        // true on the street with the wide bends: the lines follow the UV
uniform bool markings = true;          // false on the crossings

// Near a curved corner the edge line stops, because there the line follows the curve.
// Metres without a line: x = left side at the end, y = right side at the end,
// z = left side at the start, w = right side at the start
instance uniform vec4 no_edge = vec4(0.0);

varying vec3 place;   // position in the world, in metres: for the photo, so streets join without seams
varying vec3 road;    // position on this street: x = across, z = along

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road = follow_uv ? vec3(UV.x, 0.0, UV.y) : VERTEX;
}

// 1 inside a line, 0 outside, with soft edges
float line(float distance_to_middle, float half_width) {
	float blur = fwidth(distance_to_middle) + 0.005;
	return 1.0 - smoothstep(half_width - blur, half_width + blur, distance_to_middle);
}

void fragment() {
	vec2 uv = place.xz / 4.0;   // one photo covers 4 x 4 metres
	vec3 color = texture(asphalt_color, uv).rgb;
	float grain = texture(asphalt_rough, uv).r;
	float big = texture(patches, place.xz / 37.0).r;
	float small = texture(patches, place.xz / 5.3).r;

	// Large light and dark areas, so the photo does not look repeated
	color *= mix(0.45, 0.85, big);

	if (markings) {
		// Tyres make two darker tracks in each lane
		float in_lane = mod(road.x + lane_width * 1.5, lane_width) - lane_width * 0.5;   // 0 = middle of the lane
		float tracks = exp(-pow((abs(in_lane) - 0.75) / 0.28, 2.0));
		color *= 1.0 - 0.22 * tracks;

		// Old skid marks: pairs of dark tyre lines that come and go
		float bend = road.x + (texture(patches, vec2(0.3, road.z / 90.0)).r - 0.5) * 3.0;
		float skid = line(abs(abs(bend - 1.6) - 0.7), 0.09) * smoothstep(0.55, 0.68, texture(patches, vec2(0.7, road.z / 140.0)).r);
		color *= 1.0 - 0.55 * skid * (0.6 + 0.4 * small);

		// Worn paint: two edge lines, and dashed lines between the lanes
		float edge = line(abs(abs(road.x) - lane_width * 1.5 - 0.3), 0.08);
		vec2 stop = road.x < 0.0 ? no_edge.xz : no_edge.yw;
		if (!follow_uv) edge *= step(-100.0 + stop.x, road.z) * step(road.z, 100.0 - stop.y);
		float dash = line(abs(abs(road.x) - lane_width * 0.5), 0.07) * step(fract(road.z / 12.0), 0.35);
		float worn = smoothstep(0.25, 0.55, small * 0.6 + color.g * 1.6 + 0.12);
		float paint = max(edge, dash) * worn * 0.8;
		color = mix(color, vec3(0.5, 0.49, 0.45), paint);
	}

	// Wet patches are darker and shiny
	float wet = smoothstep(0.42, 0.62, big * 0.65 + small * 0.35) * wetness;
	ALBEDO = color * mix(1.0, 0.6, wet);
	ROUGHNESS = mix(clamp(grain * 0.85, 0.5, 1.0), 0.16, wet);
	NORMAL_MAP = texture(asphalt_normal, uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.15, wet);
	SPECULAR = 0.5;
}
