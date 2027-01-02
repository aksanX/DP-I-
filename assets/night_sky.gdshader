shader_type sky;
// Night sky made from a real photo. Reflections use the full photo.
// The sky you see uses only its upper part, because our own trees make the horizon.

uniform sampler2D photo : source_color, filter_linear, repeat_enable;
uniform vec3 tint : source_color = vec3(0.8, 0.86, 1.0);
uniform float brightness = 0.3;

float random_number(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void sky() {
	float height = acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI;   // 0 = straight up, 0.5 = horizon
	float around = atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5;
	if (AT_CUBEMAP_PASS) {
		COLOR = textureLod(photo, vec2(around, height), 0.0).rgb * tint * brightness;
	} else {
		// Mix many nearby points, so the photo becomes a smooth glow
		vec3 color = vec3(0.0);
		for (int i = -8; i <= 8; i++) {
			color += textureLod(photo, vec2(around + float(i) * 0.012, min(height, 0.41)), 0.0).rgb / 17.0;
		}
		color = mix(vec3(dot(color, vec3(0.33))), color, 0.7);             // less colourful
		color *= mix(1.0, 0.4, smoothstep(0.0, 0.5, EYEDIR.y));            // darker higher up
		// Sharp little stars
		vec3 cell = floor(EYEDIR * 260.0);
		float star = step(0.998, random_number(cell)) * smoothstep(0.5, 0.2, length(fract(EYEDIR * 260.0) - 0.5));
		color += star * random_number(cell + 7.0) * 1.5 * smoothstep(0.05, 0.4, EYEDIR.y);
		COLOR = color * tint * brightness;
	}
}
